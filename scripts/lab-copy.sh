#!/usr/bin/env bash
# Copy a directory tree. Lab containers own some IOTA files as root, so a
# plain cp is tried first and a root tar in a local image is the fallback.
# Usage: ./scripts/lab-copy.sh <src> <dest>
# The destination is replaced.
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: ./scripts/lab-copy.sh <src> <dest>" >&2
  exit 1
fi

SRC="$(readlink -f "$1")"
DEST="$(readlink -f "$2" 2>/dev/null || true)"
if [[ -z "${DEST}" ]]; then
  mkdir -p "$2"
  DEST="$(readlink -f "$2")"
fi

if [[ ! -d "${SRC}" ]]; then
  echo "No directory at ${SRC}" >&2
  exit 1
fi

if [[ "${SRC}" == "${DEST}" ]]; then
  echo "Refusing to copy a directory onto itself." >&2
  exit 1
fi

rm -rf "${DEST}"
mkdir -p "${DEST}"

if cp -a "${SRC}/." "${DEST}/"; then
  exit 0
fi

echo "cp could not read every file. Copying ${SRC} as root…" >&2
rm -rf "${DEST}"
mkdir -p "${DEST}"

IMAGE=""
for candidate in \
  "${IOTA_IMAGE:-sep26_concrete/iota-localnet:v1.30.1}" \
  "ipfs/kubo:v0.34.1"
do
  if docker image inspect "${candidate}" >/dev/null 2>&1; then
    IMAGE="${candidate}"
    break
  fi
done

if [[ -z "${IMAGE}" ]]; then
  echo "Could not copy ${SRC}: some files are unreadable and no local lab image is available." >&2
  exit 1
fi

docker run --rm --user 0 --entrypoint sh \
  -v "${SRC}:/from:ro" \
  -v "${DEST}:/to" \
  "${IMAGE}" \
  -c 'cd /from && tar cf - . | tar -C /to -xf -'
