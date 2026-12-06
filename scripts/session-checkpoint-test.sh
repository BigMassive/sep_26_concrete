#!/usr/bin/env bash
# Checks checkpoint naming and the directory copy. Does not start IOTA.
# A live save/load of a running circle is a separate harness run.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail() {
  echo "checkpoint test failed: $*" >&2
  exit 1
}

# A bad name must exit before the lab is stopped.
if "${ROOT}/scripts/session-save.sh" 'has space' >/dev/null 2>&1; then
  fail "accepted a name with a space"
fi
if "${ROOT}/scripts/session-save.sh" '../escape' >/dev/null 2>&1; then
  fail "accepted a name that leaves the saves directory"
fi
if "${ROOT}/scripts/session-load.sh" 'has space' >/dev/null 2>&1; then
  fail "load accepted a name with a space"
fi

WORK="$(mktemp -d)"
trap 'rm -rf "${WORK}"' EXIT
mkdir -p "${WORK}/src/ipfs" "${WORK}/src/iota" "${WORK}/src/node"
printf 'block\n' >"${WORK}/src/marker"
printf 'pkg\n' >"${WORK}/src/iota/identity_pkg_id.txt"
mkdir -p "${WORK}/src/node"
printf '{}\n' >"${WORK}/src/node/bootstrap.json"

"${ROOT}/scripts/lab-copy.sh" "${WORK}/src" "${WORK}/dest"
[[ "$(cat "${WORK}/dest/marker")" == "block" ]] || fail "marker was not copied"
[[ "$(cat "${WORK}/dest/iota/identity_pkg_id.txt")" == "pkg" ]] || fail "package id was not copied"

# A second copy replaces the destination.
rm "${WORK}/src/marker"
printf 'again\n' >"${WORK}/src/marker"
"${ROOT}/scripts/lab-copy.sh" "${WORK}/src" "${WORK}/dest"
[[ "$(cat "${WORK}/dest/marker")" == "again" ]] || fail "destination was not replaced"
[[ ! -e "${WORK}/dest/missing" ]] || fail "unexpected file"

echo "Checkpoint copy test passed."
