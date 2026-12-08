#!/usr/bin/env bash
# Start and stop the shared automation browser (CDP) and its optional MCP client.
set -euo pipefail

cdp_unit=browser-cdp.service
mcp_unit=browser-mcp.service

usage() {
  printf '%s\n' \
    'Usage: manage-browser {on|off|status|restart|logs|url|help}' \
    '       manage-browser mcp {on|off|status|restart|logs|stdio}' \
    '  on       Start the automation browser (CDP). Leaves MCP as-is.' \
    '  off      Stop MCP first, then CDP.' \
    '  restart  Restart CDP. If MCP was active, bring it back after CDP answers.' \
    '  status   Show unit state (nonzero when inactive).' \
    '  logs     Follow the journal (Ctrl-C does not stop the browser).' \
    '  url      Start the browser if needed, then print only the CDP URL.' \
    '  mcp on   Start MCP, starting CDP first if it is down.' \
    '  mcp off  Stop MCP only. CDP stays up.' \
    '  mcp stdio  Start CDP, then attach Playwright MCP over stdio. Stdout is' \
    '           the JSON-RPC channel; progress goes to stderr. Use --attach-only' \
    '           to leave CDP startup to manage-browser on. Other arguments go to @playwright/mcp.' \
    'The desk browser is not part of this command.'
}

read_conf() {
  local conf="${BROWSER_MANAGE_CONF:-/etc/browser/manage.conf}" key value
  NEEDS_SESSION=0
  CDP_PORT=9222
  CDP_BACKEND_PORT=""
  MCP_PACKAGE="@playwright/mcp"
  MCP_CAPS="testing,devtools,storage"
  MCP_OUTPUT_DIR=""
  MCP_VIEWPORT="1280x720"
  [[ -f "$conf" ]] || return 0
  while IFS='=' read -r key value; do
    case "$key" in
      NEEDS_SESSION) NEEDS_SESSION="$value" ;;
      CDP_PORT) CDP_PORT="$value" ;;
      CDP_BACKEND_PORT) CDP_BACKEND_PORT="$value" ;;
      MCP_PACKAGE) [[ -z "$value" ]] || MCP_PACKAGE="$value" ;;
      MCP_CAPS) [[ -z "$value" ]] || MCP_CAPS="$value" ;;
      MCP_OUTPUT_DIR) MCP_OUTPUT_DIR="$value" ;;
      MCP_VIEWPORT) [[ -z "$value" ]] || MCP_VIEWPORT="$value" ;;
    esac
  done <"$conf"
  [[ -n "$CDP_BACKEND_PORT" ]] || CDP_BACKEND_PORT="$CDP_PORT"
}

units_for_logs() {
  if mcp_installed; then
    printf '%s\n' "$cdp_unit" "$mcp_unit"
  else
    printf '%s\n' "$cdp_unit"
  fi
}

failure() {
  local unit
  local -a units=() journal=(--user)
  printf 'Error: %s\n' "$1" >&2
  while IFS= read -r unit; do
    units+=("$unit")
    journal+=(-u "$unit")
  done < <(units_for_logs)
  systemctl --user status "${units[@]}" --no-pager >&2 || true
  printf '\nRecent browser logs:\n' >&2
  journalctl "${journal[@]}" -b -n 30 --no-pager >&2 || true
  printf '\nTry: manage-browser status / manage-browser logs\n' >&2
  return 1
}

active_state() {
  systemctl --user show "$1" --property=ActiveState --value
}

mcp_installed() {
  [[ "$(systemctl --user show "$mcp_unit" --property=LoadState --value)" == loaded ]]
}

import_session() {
  local variable
  # DISPLAY is intentionally omitted: Helium's ozone auto-hint then picks X11
  # and the user unit dies with "Missing X server or $DISPLAY".
  local -a environment=(WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE)
  if [[ "$NEEDS_SESSION" != 1 ]]; then
    return 0
  fi
  if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" || -z "${WAYLAND_DISPLAY:-}" ]]; then
    printf '%s\n' \
      'Error: no Hyprland session found (WAYLAND_DISPLAY or HYPRLAND_INSTANCE_SIGNATURE is missing).' \
      'Run manage-browser on from a terminal inside the Hyprland session.' >&2
    return 1
  fi
  # A long-lived terminal manager can pass down the previous login's session ID.
  # Prefer the caller's live session; only recover automatically if unambiguous.
  local session
  if ! session="$(hyprctl -j instances | jq -er --arg id "$HYPRLAND_INSTANCE_SIGNATURE" '
    (map(select(.instance == $id))[0] // if length == 1 then .[0] else empty end)
    | select((.instance // "") != "" and (.wl_socket // "") != "")
    | [.instance, .wl_socket] | @tsv
  ')"; then
    printf 'Error: cannot identify a live Hyprland session. Run manage-browser on from a fresh desktop terminal.\n' >&2
    return 1
  fi
  IFS=$'\t' read -r HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY <<< "$session"
  export HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY
  export XDG_SESSION_TYPE=wayland
  environment+=(XDG_SESSION_TYPE)
  for variable in XDG_CURRENT_DESKTOP DBUS_SESSION_BUS_ADDRESS; do
    [[ -z "${!variable:-}" ]] || environment+=("$variable")
  done
  if ! systemctl --user import-environment "${environment[@]}"; then
    failure 'Could not import the Hyprland environment into the user service manager.'
    return 1
  fi
  # Drop a stale DISPLAY so PassEnvironment / residual manager env cannot
  # push Helium onto the X11 ozone path.
  systemctl --user unset-environment DISPLAY XAUTHORITY 2>/dev/null || true
}

cdp_answers() {
  curl -sf --max-time 1 "http://127.0.0.1:${CDP_PORT}/json/version" >/dev/null
}

ensure_cdp_port_available() {
  if [[ "$(active_state "$cdp_unit")" == active ]]; then
    return 0
  fi
  if cdp_answers; then
    printf '%s\n' \
      "Error: http://127.0.0.1:${CDP_PORT}/json/version already answers, but ${cdp_unit} is not active." \
      'Another browser is holding the automation CDP port. Quit that process, then retry.' >&2
    return 1
  fi
}

wait_for_unit() {
  local unit="$1" expected="$2" state attempt
  for ((attempt = 0; attempt < 20; attempt++)); do
    state="$(active_state "$unit")" || return 1
    [[ "$state" == "$expected" ]] && return 0
    [[ "$expected" == active && "$state" == failed ]] && break
    sleep 0.25
  done
  printf 'Service state: %s=%s (expected %s).\n' "$unit" "$state" "$expected" >&2
  return 1
}

wait_for_cdp() {
  local attempt
  for ((attempt = 0; attempt < 60; attempt++)); do
    if cdp_answers; then
      if [[ "$(active_state "$cdp_unit")" == active ]]; then
        return 0
      fi
      printf 'CDP answered on port %s but %s is not active.\n' "$CDP_PORT" "$cdp_unit" >&2
      return 1
    fi
    if [[ "$(active_state "$cdp_unit")" == failed ]]; then
      break
    fi
    sleep 0.5
  done
  printf 'CDP did not answer on http://127.0.0.1:%s/json/version.\n' "$CDP_PORT" >&2
  return 1
}

start_cdp() {
  local action="$1"
  if ! import_session; then
    return 1
  fi
  if [[ "$action" != restart ]] && ! ensure_cdp_port_available; then
    return 1
  fi
  if [[ "$action" == restart ]]; then
    printf 'Restarting the automation browser...\n'
  else
    printf 'Starting the automation browser...\n'
  fi
  if ! systemctl --user "$action" "$cdp_unit"; then
    failure 'Could not start the automation browser.'
    return 1
  fi
  if ! wait_for_unit "$cdp_unit" active; then
    failure 'The automation browser did not become active.'
    return 1
  fi
  if ! wait_for_cdp; then
    failure "The automation browser did not open CDP on port ${CDP_PORT}."
    return 1
  fi
  if [[ "$CDP_BACKEND_PORT" != "$CDP_PORT" ]]; then
    printf 'Automation browser is ON (CDP http://127.0.0.1:%s, backend %s).\n' \
      "$CDP_PORT" "$CDP_BACKEND_PORT"
  else
    printf 'Automation browser is ON (CDP http://127.0.0.1:%s).\n' "$CDP_PORT"
  fi
}

stop_unit() {
  local unit="$1"
  if ! systemctl --user stop "$unit"; then
    failure "Could not stop ${unit}."
    return 1
  fi
  if ! wait_for_unit "$unit" inactive; then
    failure "${unit} did not become inactive."
    return 1
  fi
}

browser_off() {
  printf 'Stopping the automation browser...\n'
  if mcp_installed; then
    if ! stop_unit "$mcp_unit"; then
      return 1
    fi
  fi
  if ! stop_unit "$cdp_unit"; then
    return 1
  fi
  printf '%s\n' 'Automation browser is OFF.'
}

browser_on() {
  start_cdp start
}

# CDP URL only, on stdout: for scripts that need the endpoint and nothing else.
browser_url() {
  browser_on >&2
  printf 'http://127.0.0.1:%s\n' "$CDP_PORT"
}

# Attach-only Playwright MCP over stdio. Harnesses spawn this as their MCP
# command; stdout is the JSON-RPC channel, so every message goes to stderr.
mcp_stdio() {
  local -a args=(
    --cdp-endpoint "http://127.0.0.1:${CDP_BACKEND_PORT}"
    --caps "$MCP_CAPS"
    --save-session
    --viewport-size "$MCP_VIEWPORT"
  )
  [[ -z "$MCP_OUTPUT_DIR" ]] || args+=(--output-dir "$MCP_OUTPUT_DIR")
  if ! command -v npx >/dev/null 2>&1; then
    printf 'Error: npx not found on PATH; Playwright MCP needs Node.js.\n' >&2
    return 1
  fi
  if [[ "${1:-}" == --attach-only ]]; then
    shift
  else
    browser_on >&2
  fi
  exec npx -y "$MCP_PACKAGE" "${args[@]}" "$@"
}

browser_restart() {
  local mcp_was_active=0
  if mcp_installed && [[ "$(active_state "$mcp_unit")" == active ]]; then
    mcp_was_active=1
    if ! stop_unit "$mcp_unit"; then
      return 1
    fi
  fi
  if ! start_cdp restart; then
    return 1
  fi
  if [[ "$mcp_was_active" == 1 ]]; then
    mcp_on
  fi
}

mcp_on() {
  if ! mcp_installed; then
    printf '%s\n' 'Error: MCP unit is not installed (modules.browser.mcp.enable).' >&2
    return 1
  fi
  if [[ "$(active_state "$cdp_unit")" != active ]]; then
    if ! start_cdp start; then
      return 1
    fi
  elif ! wait_for_cdp; then
    failure "CDP is active but not answering on port ${CDP_PORT}."
    return 1
  fi
  printf 'Starting Playwright MCP...\n'
  if ! systemctl --user start "$mcp_unit"; then
    failure 'Could not start Playwright MCP.'
    return 1
  fi
  if ! wait_for_unit "$mcp_unit" active; then
    failure 'Playwright MCP did not become active.'
    return 1
  fi
  printf '%s\n' 'Playwright MCP is ON. The automation browser stays up if you stop MCP.'
}

mcp_off() {
  if ! mcp_installed; then
    printf '%s\n' 'Error: MCP unit is not installed (modules.browser.mcp.enable).' >&2
    return 1
  fi
  printf 'Stopping Playwright MCP...\n'
  if ! stop_unit "$mcp_unit"; then
    return 1
  fi
  printf '%s\n' 'Playwright MCP is OFF. The automation browser is still running.'
}

mcp_restart() {
  if ! mcp_installed; then
    printf '%s\n' 'Error: MCP unit is not installed (modules.browser.mcp.enable).' >&2
    return 1
  fi
  if [[ "$(active_state "$cdp_unit")" != active ]]; then
    if ! start_cdp start; then
      return 1
    fi
  elif ! wait_for_cdp; then
    failure "CDP is active but not answering on port ${CDP_PORT}."
    return 1
  fi
  printf 'Restarting Playwright MCP...\n'
  if ! systemctl --user restart "$mcp_unit"; then
    failure 'Could not restart Playwright MCP.'
    return 1
  fi
  if ! wait_for_unit "$mcp_unit" active; then
    failure 'Playwright MCP did not become active.'
    return 1
  fi
  printf '%s\n' 'Playwright MCP restarted.'
}

show_status() {
  local -a units=()
  if [[ "${1:-}" == mcp ]]; then
    units+=("$mcp_unit")
  else
    while IFS= read -r unit; do
      units+=("$unit")
    done < <(units_for_logs)
  fi
  systemctl --user status "${units[@]}" --no-pager
}

follow_logs() {
  local -a args=()
  local unit
  if [[ "${1:-}" == mcp ]]; then
    args+=(-u "$mcp_unit")
  else
    while IFS= read -r unit; do
      args+=(-u "$unit")
    done < <(units_for_logs)
  fi
  printf '%s\n' 'Following browser logs (Ctrl-C exits without stopping the browser)...'
  journalctl --user "${args[@]}" -b -n 100 -f
}

read_conf

if [[ "${1:-help}" == mcp ]]; then
  if [[ "${2:-help}" == stdio ]]; then
    shift 2
    mcp_stdio "$@"
    exit $?
  fi
  if (( $# > 2 )); then
    usage >&2
    exit 2
  fi
  case "${2:-help}" in
    on) mcp_on ;;
    off) mcp_off ;;
    restart) mcp_restart ;;
    status) show_status mcp ;;
    logs) follow_logs mcp ;;
    help|-h|--help) usage ;;
    *) usage >&2; exit 2 ;;
  esac
  exit 0
fi

if (( $# > 1 )); then
  usage >&2
  exit 2
fi

case "${1:-help}" in
  on) browser_on ;;
  off) browser_off ;;
  restart) browser_restart ;;
  status) show_status ;;
  logs) follow_logs ;;
  url) browser_url ;;
  help|-h|--help) usage ;;
  *) usage >&2; exit 2 ;;
esac
