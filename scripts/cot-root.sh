#!/usr/bin/env bash
# Read or fill the shared cot_root object.
#   cot-root.sh status
#   cot-root.sh set 0xIDENTITY_OBJECT_ID
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOTA_DATA="${ROOT}/lab/data/iota"
PKG_FILE="${IOTA_DATA}/cot_root_pkg_id.txt"
OBJ_FILE="${IOTA_DATA}/cot_root_object_id.txt"
# shellcheck source=iota-cli.sh
source "${ROOT}/scripts/iota-cli.sh"

cmd="${1:-status}"
[[ -f "${PKG_FILE}" && -f "${OBJ_FILE}" ]] || {
  echo "missing cot_root ids — run ./scripts/cot-root-publish.sh" >&2
  exit 1
}
PKG_ID=$(tr -d '[:space:]' <"${PKG_FILE}")
ROOT_ID=$(tr -d '[:space:]' <"${OBJ_FILE}")

if [[ "${cmd}" == "status" ]]; then
  iota_cli client object "${ROOT_ID}" --json
  exit 0
fi

if [[ "${cmd}" != "set" ]]; then
  echo "usage: cot-root.sh status | set 0xIDENTITY" >&2
  exit 1
fi
G_ID="${2:-}"
[[ -n "${G_ID}" ]] || { echo "identity object id required" >&2; exit 1; }

RESP=$(mktemp)
ERR=$(mktemp)
trap 'rm -f "${RESP}" "${ERR}"' EXIT
iota_cli client ptb \
  --assign root "@${ROOT_ID}" \
  --move-call "${PKG_ID}::root::set_g" root "@${G_ID}" \
  --gas-budget 50000000 \
  --json >"${RESP}" 2>"${ERR}" || {
  echo "cot_root set_g failed:" >&2
  cat "${ERR}" >&2
  tail -n 40 "${RESP}" >&2
  exit 1
}
python3 - "${RESP}" "${ERR}" <<'PY'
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
    raise SystemExit(open(sys.argv[2]).read()[-2000:])
status = (data.get("effects") or {}).get("status") or {}
if status.get("status") not in (None, "success"):
    raise SystemExit(f"tx failed: {status}")
print(json.dumps({"digest": data.get("digest"), "filled": True}))
PY
