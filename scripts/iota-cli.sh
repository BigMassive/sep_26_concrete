# Lab harness helper. Prefer the already-running localnet container so a
# ContentHead move does not pay for a fresh `docker run` each time.
iota_cli() {
  local img="${IOTA_IMAGE:-sep26_concrete/iota-localnet:v1.30.1}"
  local data="${IOTA_DATA:?}"
  if docker inspect -f '{{.State.Running}}' sep26_lab_iota 2>/dev/null | grep -qx true; then
    timeout --signal=TERM 50 docker exec -e IOTA_CONFIG_DIR=/data/iota-config sep26_lab_iota iota "$@"
  else
    timeout --signal=TERM 50 docker run --rm --network host --entrypoint iota \
      -e IOTA_CONFIG_DIR=/data/iota-config \
      -v "${data}:/data/iota-config" \
      "${img}" \
      "$@"
  fi
}
