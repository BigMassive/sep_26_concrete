#!/usr/bin/env bash
# Replace the lab with a named checkpoint and start it. No new Identity publish.
# Usage: ./scripts/session-load.sh [--godot] <name>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN="${ROOT}/lab/run"
WITH_GODOT=0
NAME=""

for arg in "$@"; do
  case "${arg}" in
    --godot) WITH_GODOT=1 ;;
    -h|--help)
      echo "Usage: ./scripts/session-load.sh [--godot] <name>"
      exit 0
      ;;
    *)
      if [[ -n "${NAME}" ]]; then
        echo "Unexpected argument: ${arg}" >&2
        exit 1
      fi
      NAME="${arg}"
      ;;
  esac
done

if [[ -z "${NAME}" ]]; then
  echo "Usage: ./scripts/session-load.sh [--godot] <name>" >&2
  exit 1
fi

if [[ ! "${NAME}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$ ]]; then
  echo "Checkpoint name must be letters, digits, dot, underscore, or hyphen." >&2
  exit 1
fi

SRC="${ROOT}/lab/saves/${NAME}"
if [[ ! -d "${SRC}/data" ]]; then
  echo "No checkpoint named ${NAME} at lab/saves/${NAME}/." >&2
  exit 1
fi

MINT="block"
if [[ -f "${SRC}/hqdm-mint" ]]; then
  MINT="$(tr -d '[:space:]' <"${SRC}/hqdm-mint")"
fi

"${ROOT}/scripts/check-host.sh"
echo "Stopping whatever is running…"
"${ROOT}/scripts/session-down.sh" --keep
"${ROOT}/scripts/lab-down.sh" --wipe

echo "Restoring checkpoint ${NAME}…"
"${ROOT}/scripts/lab-copy.sh" "${SRC}/data" "${ROOT}/lab/data"
"${ROOT}/scripts/lab-up.sh"

# shellcheck source=session-common.sh
source "${ROOT}/scripts/session-common.sh"
mkdir -p "${RUN}"
export HQDM_MINT="${MINT}"
launch_detached node "${ROOT}/scripts/node-up.sh"
wait_for_otp

if [[ "${WITH_GODOT}" -eq 1 ]]; then
  launch_detached godot "${ROOT}/scripts/godot-up.sh"
fi

cat <<EOF

Checkpoint ${NAME} is running.

  OTP health:  http://127.0.0.1:4000/health
  Node log:    lab/run/node.log
  HQDM mint:   ${HQDM_MINT}
  Godot:       $([[ "${WITH_GODOT}" -eq 1 ]] && echo "window open (lab/run/godot.log)" || echo "not started (pass --godot)")
  Stop:        ./scripts/session-down.sh

EOF
