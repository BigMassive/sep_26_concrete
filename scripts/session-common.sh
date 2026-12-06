#!/usr/bin/env bash
# Shared by session-up and session-load. Source this file. Do not execute it.
# Expects ROOT and RUN.

launch_detached() {
  local name="$1"
  shift
  : >"${RUN}/${name}.log"
  rm -f "${RUN}/${name}.pid"
  setsid nohup bash -c 'echo $$ >"$1"; shift; exec "$@"' _ "${RUN}/${name}.pid" "$@" \
    >>"${RUN}/${name}.log" 2>&1 </dev/null &
  local i
  for i in $(seq 1 50); do
    if [[ -s "${RUN}/${name}.pid" ]] && kill -0 "$(cat "${RUN}/${name}.pid")" 2>/dev/null; then
      return 0
    fi
    sleep 0.1
  done
  echo "Failed to launch ${name}. Log:" >&2
  cat "${RUN}/${name}.log" >&2 || true
  return 1
}

wait_for_otp() {
  echo "Waiting for OTP on http://127.0.0.1:4000 …"
  local ready=0
  for _ in $(seq 1 180); do
    if curl -sf "http://127.0.0.1:4000/health" >/dev/null 2>&1; then
      ready=1
      break
    fi
    if ! kill -0 "$(cat "${RUN}/node.pid")" 2>/dev/null; then
      echo "OTP exited before /health answered. Log:" >&2
      tail -n 40 "${RUN}/node.log" >&2 || true
      return 1
    fi
    sleep 1
  done
  if [[ "${ready}" -ne 1 ]]; then
    echo "OTP did not answer /health in time. Log:" >&2
    tail -n 40 "${RUN}/node.log" >&2 || true
    return 1
  fi
}
