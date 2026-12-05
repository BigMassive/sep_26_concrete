#!/usr/bin/env bash
# Publish the first-party cot_root package. The shared Root object is the
# one place G's Identity id is stored (ADR 0013). Harness files remember
# how to find that object. They do not remember G.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOTA_DATA="${ROOT}/lab/data/iota"
PKG_SRC="${ROOT}/lab/move/cot_root"
PKG_OUT="${IOTA_DATA}/cot_root_pkg_id.txt"
OBJ_OUT="${IOTA_DATA}/cot_root_object_id.txt"
IOTA_IMG="${IOTA_IMAGE:-sep26_concrete/iota-localnet:v1.30.1}"

curl -sf -X POST http://127.0.0.1:9000 \
  -H 'Content-Type: application/json' \
  -d '{"jsonrpc":"2.0","id":1,"method":"iota_getLatestCheckpointSequenceNumber","params":[]}' >/dev/null \
  || { echo "IOTA RPC not up — run ./scripts/lab-up.sh first" >&2; exit 1; }

echo "Publishing cot_root…"
RESP_FILE=$(mktemp)
ERR_FILE=$(mktemp)
docker run --rm --network host --entrypoint bash \
  -e IOTA_CONFIG_DIR=/data/iota-config \
  -v "${IOTA_DATA}:/data/iota-config" \
  -v "${PKG_SRC}:/pkg" \
  "${IOTA_IMG}" \
  -lc 'iota client publish --silence-warnings --json --gas-budget 500000000 /pkg' \
  >"${RESP_FILE}" 2>"${ERR_FILE}" || {
  echo "cot_root publish failed:" >&2
  tail -n 80 "${ERR_FILE}" >&2
  exit 1
}

python3 - "${RESP_FILE}" "${PKG_OUT}" "${OBJ_OUT}" <<'PY'
import json, sys
raw = open(sys.argv[1]).read()
data = None
for i, ch in enumerate(raw):
    if ch != "{":
        continue
    try:
        data = json.loads(raw[i:])
        break
    except json.JSONDecodeError:
        continue
if not data:
    raise SystemExit("no JSON in cot_root publish response")
pkg = obj = None
for ch in data.get("objectChanges") or []:
    if ch.get("type") == "published":
        pkg = ch.get("packageId")
    ot = ch.get("objectType") or ""
    if ch.get("type") == "created" and ot.endswith("::root::Root"):
        obj = ch.get("objectId")
if not pkg or not obj:
    raise SystemExit(f"package or Root object missing (pkg={pkg}, obj={obj})")
open(sys.argv[2], "w").write(pkg + "\n")
open(sys.argv[3], "w").write(obj + "\n")
print(f"COT_ROOT_PKG_ID={pkg}")
print(f"COT_ROOT_OBJECT_ID={obj}")
PY
echo "Wrote ${PKG_OUT} and ${OBJ_OUT}"
