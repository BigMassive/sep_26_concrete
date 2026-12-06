#!/usr/bin/env bash
# Stop the lab and copy it to a named checkpoint. Harness only (ADR 0015).
# Usage: ./scripts/session-save.sh <name>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN="${ROOT}/lab/run"

if [[ $# -ne 1 || "${1}" == "-h" || "${1}" == "--help" ]]; then
  echo "Usage: ./scripts/session-save.sh <name>"
  echo "Stops the lab and copies lab/data to lab/saves/<name>/. Does not publish anything."
  exit 0
fi

NAME="$1"
if [[ ! "${NAME}" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$ ]]; then
  echo "Checkpoint name must be letters, digits, dot, underscore, or hyphen." >&2
  exit 1
fi

if [[ ! -d "${ROOT}/lab/data" ]]; then
  echo "No lab/data to save. Start a session first." >&2
  exit 1
fi

MINT="block"
if [[ -f "${RUN}/hqdm-mint" ]]; then
  MINT="$(tr -d '[:space:]' <"${RUN}/hqdm-mint")"
fi

echo "Stopping the lab so the copy is quiet…"
"${ROOT}/scripts/session-down.sh" --keep

DEST="${ROOT}/lab/saves/${NAME}"
mkdir -p "${ROOT}/lab/saves"
if [[ -d "${DEST}" ]]; then
  echo "Replacing checkpoint ${NAME}."
fi

"${ROOT}/scripts/lab-copy.sh" "${ROOT}/lab/data" "${DEST}/data"
printf '%s\n' "${MINT}" >"${DEST}/hqdm-mint"

echo "Checkpoint ${NAME} is in lab/saves/${NAME}/ (HQDM mint: ${MINT})."
echo "The lab is stopped. Continue it with ./scripts/session-load.sh ${NAME}"
