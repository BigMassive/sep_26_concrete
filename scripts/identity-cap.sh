#!/usr/bin/env bash
# Print the ControllerCap id the lab wallet owns for an Identity object.
# ADR 0013: this lookup replaces iota_heads.json.
# Env: IDENTITY_OBJECT_ID
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOTA_DATA="${ROOT}/lab/data/iota"
# shellcheck source=iota-cli.sh
source "${ROOT}/scripts/iota-cli.sh"

OBJ="${IDENTITY_OBJECT_ID:-}"
[[ -n "${OBJ}" ]] || { echo "IDENTITY_OBJECT_ID required" >&2; exit 1; }
OBJ="${OBJ#0x}"

RESP=$(mktemp)
ERR=$(mktemp)
trap 'rm -f "${RESP}" "${ERR}"' EXIT
iota_cli client objects --json >"${RESP}" 2>"${ERR}" || {
  echo "iota client objects failed:" >&2
  cat "${ERR}" >&2
  exit 1
}

python3 - "${RESP}" "${OBJ}" <<'PY'
import json, sys
raw = open(sys.argv[1]).read()
want = sys.argv[2].lower()
data = None
for i, ch in enumerate(raw):
    if ch not in "[{":
        continue
    try:
        data = json.loads(raw[i:])
        break
    except json.JSONDecodeError:
        continue
if data is None:
    raise SystemExit("no JSON from iota client objects")
items = data if isinstance(data, list) else data.get("data") or data.get("objects") or []
for item in items:
    content = ((item.get("data") or {}).get("content") or item.get("content") or {})
    type_ = content.get("type") or ""
    fields = content.get("fields") or {}
    controlled = str(fields.get("controller_of") or "").lower().removeprefix("0x")
    if type_.endswith("::controller::ControllerCap") and controlled == want:
        oid = (item.get("data") or {}).get("objectId") or item.get("objectId")
        print(json.dumps({"controller_cap_id": oid}))
        raise SystemExit(0)
raise SystemExit(f"no ControllerCap for 0x{want}")
PY
