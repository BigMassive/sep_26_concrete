#!/usr/bin/env bash
# Load a finished-genesis checkpoint and log Helen in.
# Usage: ./scripts/session-reload-check.sh <checkpoint>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="${1:-}"
if [[ -z "${NAME}" ]]; then
  echo "Usage: ./scripts/session-reload-check.sh <checkpoint>" >&2
  exit 1
fi

"${ROOT}/scripts/session-load.sh" "${NAME}"

# A circle founded on the paper labels still logs in with paper-helen-sk.
# A circle founded from a sidecar seed sets HELEN_SEED to that seed hex.
HELEN_SECRET="${HELEN_SEED:-paper-helen-sk}"
login="$(curl -sf -m 30 -X POST http://127.0.0.1:4000/v1/session/login \
  -H 'content-type: application/json' \
  -d "{\"username\":\"Helen\",\"pin\":\"13579\",\"private_key\":\"${HELEN_SECRET}\"}")"
python3 -c 'import json,sys; d=json.loads(sys.argv[1]); assert d.get("principal",{}).get("display_name")=="Helen", d' "${login}"
echo "Helen logged in."

curl -sf http://127.0.0.1:4000/v1/bootstrap | python3 -c '
import json, sys
cot = json.load(sys.stdin).get("cot") or {}
for key in ("g_did", "foundation_did", "hqdm_did", "data_types_did"):
    val = cot.get(key) or ""
    assert val.startswith("did:iota:"), (key, val)
    print(f"{key} {val}")
'
echo "Reload check passed for ${NAME}."
