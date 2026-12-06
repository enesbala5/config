#!/usr/bin/env bash
# Push misc/mcp/mcp.json into a Hermes or OpenHands guest and prune MCP
# servers this helper previously synced.
#
# Host-local stdio servers, localhost URLs, disabled entries, and the browser
# server names (playwright, helium-browser) are not part of the managed set.
# configure-browser-mcp.sh owns the browser entry. Servers absent from
# <config-dir>/.config-mcp-origin were never synced from this repo and stay.
# Hermes writes /etc/hermes/config.yaml, which every profile loads.
#
# Secrets are expanded in the guest from MCP_SECRETS (default
# /run/agenix/mcp-secrets.json) overlaid with matching variables from the host
# environment. The guest config is mode 0600. Nothing secret is printed.
#
# Usage:
#   VM_NAME=<instance> sync-managed-mcp.sh hermes|openhands
#
# Sourced by tests for write_mcp_overlay. set -euo pipefail applies only when
# the sync function runs, so sourcing does not change the caller's shell.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CANONICAL="${MCP_CANONICAL:-$REPO_ROOT/misc/mcp/mcp.json}"
SECRETS_PATH="${MCP_SECRETS:-/run/agenix/mcp-secrets.json}"
PY_SCRIPT="${MCP_GUEST_PY:-$SCRIPT_DIR/guest_mcp.py}"

json_str() {
  local s=$1
  s=${s//\\/\\\\}
  s=${s//\"/\\\"}
  s=${s//$'\n'/\\n}
  s=${s//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  printf '"%s"' "$s"
}

# Flat JSON object of ${VAR} names from the catalog that are set on the host.
# Host environment wins over the secrets file, matching mcp-sync.mjs.
write_mcp_overlay() {
  local canonical="$1"
  local out="$2"
  local extracted token name val first=1 old_umask
  # pipefail is on while syncing. `|| true` covers a catalog with no ${VAR}.
  extracted="$(grep -oE '\$\{[A-Za-z_][A-Za-z0-9_]*\}' "$canonical" | LC_ALL=C sort -u || true)"
  old_umask="$(umask)"
  umask 077
  {
    printf '{'
    if [[ -n "$extracted" ]]; then
      while IFS= read -r token; do
        name="${token#\$\{}"
        name="${name%\}}"
        [[ -n "$name" ]] || continue
        val="${!name-}"
        [[ -n "$val" ]] || continue
        if [[ "$first" -eq 0 ]]; then
          printf ','
        fi
        first=0
        printf '%s:%s' "$(json_str "$name")" "$(json_str "$val")"
      done <<<"$extracted"
    fi
    printf '}\n'
  } >"$out"
  umask "$old_umask"
}

push_guest_file() {
  local src="$1"
  local dest="$2"
  local mode="$3"
  if [[ -r "$src" ]]; then
    incus file push "$src" "${VM_NAME}${dest}" -p --mode "$mode" --uid 0 --gid 0
  else
    sudo cat "$src" | incus file push - "${VM_NAME}${dest}" -p --mode "$mode" --uid 0 --gid 0
  fi
}

cleanup_guest_temps() {
  if [[ -n "${VM_NAME:-}" ]]; then
    incus exec "$VM_NAME" -- rm -f \
      /tmp/config-mcp-canonical.json \
      /tmp/config-mcp-secrets.json \
      /tmp/config-mcp-overlay.json || true
  fi
}

sync_managed_mcp() {
  local role="$1"
  set -euo pipefail
  case "$role" in
    hermes | openhands) ;;
    *)
      echo "usage: VM_NAME=<instance> $0 hermes|openhands" >&2
      exit 2
      ;;
  esac
  VM_NAME="${VM_NAME:?VM_NAME must name the target Incus instance}"
  if [[ ! -f "$CANONICAL" ]]; then
    echo "Error: canonical MCP catalog not found: ${CANONICAL}" >&2
    exit 1
  fi
  if [[ ! -f "$PY_SCRIPT" ]]; then
    echo "Error: guest MCP helper not found: ${PY_SCRIPT}" >&2
    exit 1
  fi

  local overlay empty
  overlay="$(mktemp)"
  empty="$(mktemp)"
  chmod 600 "$overlay"
  printf '{}\n' >"$empty"
  # EXIT, not RETURN: an early `exit` in this function must still delete the
  # secret temp files. Paths are expanded now so the trap does not depend on
  # locals that disappear when the shell is leaving.
  trap "rm -f '$overlay' '$empty'; cleanup_guest_temps" EXIT

  write_mcp_overlay "$CANONICAL" "$overlay"
  push_guest_file "$CANONICAL" /tmp/config-mcp-canonical.json 0644
  if [[ -e "$SECRETS_PATH" ]]; then
    push_guest_file "$SECRETS_PATH" /tmp/config-mcp-secrets.json 0600
  else
    echo "note: ${SECRETS_PATH} not found; syncing only servers that need no secret" >&2
    push_guest_file "$empty" /tmp/config-mcp-secrets.json 0600
  fi
  push_guest_file "$overlay" /tmp/config-mcp-overlay.json 0600
  incus file push "$PY_SCRIPT" "${VM_NAME}/usr/local/bin/guest_mcp.py" \
    -p --mode 0755 --uid 0 --gid 0

  if [[ "$role" == "hermes" ]]; then
    if ! incus exec "$VM_NAME" -- python3 -c 'import yaml'; then
      echo "==> Installing python3-yaml on ${VM_NAME}"
      incus exec "$VM_NAME" -- bash -lc 'apt-get update -qq && apt-get install -y -qq python3-yaml'
    fi
  fi

  echo "==> Syncing managed MCP servers into ${role}..."
  incus exec "$VM_NAME" -- python3 /usr/local/bin/guest_mcp.py "$role"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  sync_managed_mcp "${1:-}"
fi
