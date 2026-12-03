#!/usr/bin/env bash
set -euo pipefail

stage="$STATE_DIRECTORY/stage"
pending="$STATE_DIRECTORY/restart-container"

restart_container() {
  if [[ -s "$pending" ]]; then
    local container
    container=$(<"$pending")
    if ! timeout 45s docker start "$container" >/dev/null; then
      echo "Failed to restart Karakeep container $container" >&2
      return 1
    fi
    rm -f -- "$pending"
  fi
}

case "${1:-}" in
  backup)
    # Recover a pending restart left by a failed cleanup before doing anything else.
    restart_container
    # Check credentials/repository availability before taking Karakeep offline.
    restic cat config >/dev/null
    container=$(docker ps --no-trunc --filter "volume=$KARAKEEP_VOLUME" --format '{{.ID}}')
    if [[ ! "$container" =~ ^[0-9a-f]{64}$ ]]; then
      echo "Expected exactly one running container using $KARAKEEP_VOLUME" >&2
      exit 1
    fi
    source=$(docker inspect "$container" --format \
      '{{range .Mounts}}{{if and (eq .Destination "/data") .RW}}{{.Name}} {{.Source}}{{end}}{{end}}')
    if [[ "$source" != "$KARAKEEP_VOLUME /"* ]]; then
      echo "Expected $KARAKEEP_VOLUME mounted read/write at /data" >&2
      exit 1
    fi
    source=${source#"$KARAKEEP_VOLUME "}
    if [[ ! -d "$source" ]]; then
      echo "Karakeep volume is not accessible from the host" >&2
      exit 1
    fi

    rm -rf -- "$stage"
    mkdir -- "$stage"
    printf '%s\n' "$container" > "$pending.tmp"
    mv -f -- "$pending.tmp" "$pending"
    docker stop --time 30 "$container" >/dev/null
    running=$(docker ps --filter "volume=$KARAKEEP_VOLUME" --format '{{.ID}}')
    if [[ -n "$running" ]]; then
      echo "A container is still using the Karakeep volume" >&2
      exit 1
    fi
    cp -a --reflink=auto -- "$source" "$stage/data"
    restart_container

    cd "$stage"
    restic backup --tag karakeep --tag automated data
    restic forget --tag karakeep --group-by host,paths,tags \
      --keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune
    ;;
  cleanup)
    result=${SERVICE_RESULT:-unknown}
    if ! restart_container; then result="$result; restart failed"; fi
    if ! rm -rf -- "$stage" "$pending.tmp"; then result="$result; staging cleanup failed"; fi
    if [[ "$result" != success ]]; then
      echo "Karakeep backup finished with errors: $result" >&2
      timeout 20s bash "$KARAKEEP_NOTIFY" -m plain \
        "Karakeep backup failed on $KARAKEEP_HOST ($result). See journalctl -u karakeep-backup.service." || true
      exit 1
    fi
    ;;
  *)
    exit 2
    ;;
esac
