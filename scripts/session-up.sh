#!/usr/bin/env bash
# Clean lab session: wipe, IPFS + IOTA, publish Identity, detached OTP.
# Usage: ./scripts/session-up.sh [--godot] [--hqdm-full]
#   --godot      also open the windowed veneer (detached)
#   --hqdm-full  mint one DID per HQDM name (slow). The default is one block.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN="${ROOT}/lab/run"
WITH_GODOT=0
HQDM_MINT=block

for arg in "$@"; do
  case "${arg}" in
    --godot) WITH_GODOT=1 ;;
    --hqdm-full) HQDM_MINT=full ;;
    -h|--help)
      echo "Usage: ./scripts/session-up.sh [--godot] [--hqdm-full]"
      exit 0
      ;;
    *)
      echo "Unknown argument: ${arg}" >&2
      exit 1
      ;;
  esac
done

"${ROOT}/scripts/check-host.sh"
"${ROOT}/scripts/session-down.sh"

echo "Starting a clean lab session…"
"${ROOT}/scripts/lab-up.sh"
"${ROOT}/scripts/identity-publish.sh"
"${ROOT}/scripts/cot-root-publish.sh"

# shellcheck source=session-common.sh
source "${ROOT}/scripts/session-common.sh"
mkdir -p "${RUN}"
export HQDM_MINT
launch_detached node "${ROOT}/scripts/node-up.sh"
wait_for_otp

if [[ "${WITH_GODOT}" -eq 1 ]]; then
  launch_detached godot "${ROOT}/scripts/godot-up.sh"
fi

cat <<EOF

Session is up.

  OTP health:  http://127.0.0.1:4000/health
  Node log:    lab/run/node.log
  HQDM mint:   ${HQDM_MINT}
  Godot:       $([[ "${WITH_GODOT}" -eq 1 ]] && echo "window open (lab/run/godot.log)" || echo "not started (pass --godot)")
  Stop:        ./scripts/session-down.sh

EOF
