#!/usr/bin/env bash
# Move several Identity ContentHeads in one PTB.
# IDENTITY_UPDATES is a JSON list of
# {object_id, controller_cap_id, doc_hex}.
# Prints JSON: {digest}
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOTA_DATA="${ROOT}/lab/data/iota"
PKG_FILE="${IOTA_DATA}/identity_pkg_id.txt"
# shellcheck source=iota-cli.sh
source "${ROOT}/scripts/iota-cli.sh"

[[ -f "${PKG_FILE}" ]] || {
  echo "missing ${PKG_FILE} — run ./scripts/identity-publish.sh first" >&2
  exit 1
}
PKG_ID=$(tr -d '[:space:]' <"${PKG_FILE}")
[[ -n "${IDENTITY_UPDATES:-}" ]] || {
  echo "IDENTITY_UPDATES required" >&2
  exit 1
}

ARGS_FILE=$(mktemp)
RESP=$(mktemp)
ERR=$(mktemp)
cleanup() { rm -f "${ARGS_FILE}" "${RESP}" "${ERR}"; }
trap cleanup EXIT

python3 - "${ROOT}" "${PKG_ID}" "${IDENTITY_UPDATES}" "${ARGS_FILE}" <<'PY'
import json, subprocess, sys
root, pkg, raw, dest = sys.argv[1:]
specs = json.loads(raw)
if not specs:
    raise SystemExit("empty IDENTITY_UPDATES")
args = ["client", "ptb", "--gas-budget", "100000000"]
for i, spec in enumerate(specs):
    vec = subprocess.check_output(
        ["python3", f"{root}/scripts/identity-doc.py", "vec", spec["doc_hex"]],
        text=True,
    ).strip()
    args += ["--assign", f"identity{i}", f"@{spec['object_id']}"]
    args += ["--assign", f"cap{i}", f"@{spec['controller_cap_id']}"]
    args += ["--move-call", f"{pkg}::controller::borrow", f"cap{i}"]
    args += ["--assign", f"borrowed{i}"]
    args += ["--assign", f"doc{i}", f"some(vector{vec})"]
    args += ["--assign", f"expiration{i}", "none"]
    args += [
        "--move-call",
        f"{pkg}::identity::propose_update",
        f"identity{i}",
        f"borrowed{i}.0",
        f"doc{i}",
        f"expiration{i}",
        "@0x6",
    ]
    args += [
        "--move-call",
        f"{pkg}::controller::put_back",
        f"cap{i}",
        f"borrowed{i}.0",
        f"borrowed{i}.1",
    ]
args.append("--json")
with open(dest, "w", encoding="utf-8") as fh:
    json.dump(args, fh)
PY

mapfile -t PTB < <(python3 -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))))' "${ARGS_FILE}")

iota_cli "${PTB[@]}" >"${RESP}" 2>"${ERR}" || {
  echo "identity update-many PTB failed:" >&2
  cat "${ERR}" >&2
  tail -n 40 "${RESP}" >&2
  exit 1
}

python3 - "${RESP}" "${ERR}" <<'PY'
import json, sys
path, err_path = sys.argv[1:]
raw = open(path).read()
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
    raise SystemExit("no JSON in update-many response:\n" + raw[-2000:] + open(err_path).read()[-1000:])
status = (data.get("effects") or {}).get("status") or {}
if status.get("status") not in (None, "success"):
    raise SystemExit(f"tx failed: {status}")
print(json.dumps({"digest": data.get("digest")}))
PY
