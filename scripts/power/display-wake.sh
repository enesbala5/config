#!/usr/bin/env bash
# Called by hypridle in the active Hyprland session.
set -uo pipefail

reason=${1:-}
case $reason in
  sleep|idle) ;;
  *) printf 'Usage: %s {sleep|idle}\n' "$0" >&2; exit 2 ;;
esac

log() {
  logger -t hypr-display-wake -- "$reason: $*"
}

wake() {
  local reply
  reply=$(timeout 2s hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' 2>&1) && [[ $reply == ok ]]
}

awake() {
  timeout 2s hyprctl -j monitors all | jq -e 'any(.[]; .disabled == false and .dpmsStatus == true)' >/dev/null
}

log 'starting'
if ! wake; then
  log 'initial DPMS-on dispatch failed'
fi

status=0
if [[ $reason == sleep ]]; then
  # Hotplug events during sleep may not reach the profile daemon. Requery once;
  # the resident daemon still handles connector events that arrive later.
  if output=$(timeout 5s hyprdynamicmonitors run --run-once 2>&1); then
    log "monitor profile rechecked: $output"
  else
    log "monitor profile recheck failed: $output"
    status=1
  fi
fi

# Check actual compositor state, not just the dispatch acknowledgement. Only
# retry when no enabled output reports DPMS on.
for attempt in 1 2 3; do
  if awake; then
    log 'confirmed an enabled output has DPMS on'
    exit "$status"
  fi
  log "no awake output; retrying DPMS-on ($attempt/3)"
  wake || log "DPMS-on dispatch failed ($attempt/3)"
  sleep 0.25
done

if awake; then
  log 'confirmed an enabled output has DPMS on after retry'
  exit "$status"
fi
log 'no enabled output has DPMS on after retries'
exit 1
