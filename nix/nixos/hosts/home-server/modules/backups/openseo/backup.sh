#!/usr/bin/env bash
set -euo pipefail

stage="$STATE_DIRECTORY/stage"
pending="$STATE_DIRECTORY/restart-containers"
umask 077

recover_containers() {
  [[ -f "$pending" ]] || return 0
  local id running failed=0
  while IFS= read -r id; do
    if [[ ! "$id" =~ ^[a-f0-9]{64}$ ]]; then
      failed=1
      continue
    fi
    if ! running=$(timeout 10s docker inspect --format '{{.State.Running}}' "$id"); then
      failed=1
      continue
    fi
    if [[ "$running" != true ]] && ! timeout 25s docker start "$id" >/dev/null; then
      failed=1
    fi
  done < "$pending"
  if [[ "$failed" != 0 ]]; then
    echo "Failed to recover one or more OpenSEO containers; check $pending" >&2
    return 1
  fi
  rm -f -- "$pending"
}

case "${1:-}" in
  backup)
    recover_containers
    # Fail before taking the stack offline if the repository isn't ready.
    restic cat config >/dev/null
    export COMPOSE_FILE="$OPENSEO_COMPOSE"
    export COMPOSE_PROJECT_NAME="$OPENSEO_PROJECT"
    cd "$(dirname -- "$COMPOSE_FILE")"

    rm -rf -- "$stage"
    mkdir -p -- "$stage/deployment"
    # These contain credentials. Only stage them in the private state directory.
    cp -- "$COMPOSE_FILE" .env "$OPENSEO_PROXY" "$stage/deployment/"

    # Upstream restarts the stack in finally. Also record the running containers
    # for systemd's post-stop cleanup in case of a timeout or a killed process.
    ids=()
    for service in storage runtime crawl-gateway web; do
      id=$(docker compose ps -q --no-trunc --status running "$service")
      if [[ ! "$id" =~ ^[a-f0-9]{64}$ ]]; then
        echo "Expected one running OpenSEO container for $service" >&2
        exit 1
      fi
      if [[ "$service" == runtime ]]; then
        image=$(docker inspect --format '{{.Config.Image}}' "$id")
        expected="ghcr.io/every-app/open-seo-standalone:$OPENSEO_VERSION"
        if [[ "$image" != "$expected" && "$image" != "$expected"@sha256:* ]]; then
          echo "OpenSEO runtime version changed; review the upstream backup script pin" >&2
          exit 1
        fi
      fi
      ids+=("$id")
    done
    printf '%s\n' "${ids[@]}" > "$pending.tmp"
    mv -f -- "$pending.tmp" "$pending"

    node "$OPENSEO_BACKUP" backup "$stage/bundle"
    recover_containers

    cd "$stage"
    restic backup --tag openseo --tag automated bundle deployment
    restic forget --tag openseo --group-by host,paths,tags \
      --keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune
    ;;
  cleanup)
    result=${SERVICE_RESULT:-unknown}
    if ! recover_containers; then result="$result; restart failed"; fi
    if ! rm -rf -- "$stage" "$pending.tmp"; then result="$result; staging cleanup failed"; fi
    if [[ "$result" != success ]]; then
      echo "OpenSEO backup finished with errors: $result" >&2
      timeout 20s bash "$OPENSEO_NOTIFY" -m plain \
        "OpenSEO backup failed on $OPENSEO_HOST ($result). See journalctl -u openseo-backup.service." || true
      exit 1
    fi
    ;;
  *)
    exit 2
    ;;
esac
