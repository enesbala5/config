#!/usr/bin/env bash
# Select a hosted TikHub MCP endpoint; mcporter handles transport and schemas.
set -euo pipefail

usage() { echo 'Usage: tikhub-mcp routes | tools PLATFORM | call PLATFORM TOOL [JSON_OBJECT]' >&2; exit 2; }
cd -- "$(dirname -- "$(realpath -- "$0")")" # Ignore the caller's project config.

case ${1-} in
  routes)
    (( $# == 1 )) || usage
    exec jq -r '.mcpServers | keys[]' mcporter.json ;;
  tools) (( $# == 2 )) || usage ;;
  call) (( $# == 3 || $# == 4 )) && [[ $3 =~ ^[a-zA-Z0-9_-]+$ ]] || usage ;;
  *) usage ;;
esac

platform=$2
if ! jq -e --arg p "$platform" '.mcpServers | has($p)' mcporter.json >/dev/null; then
  echo 'Unknown TikHub platform; run tikhub-mcp routes.' >&2
  exit 2
fi
if [[ $1 == call ]]; then
  args=${4-'{}'}
  jq -e -s 'length == 1 and (.[0] | type == "object")' >/dev/null <<<"$args" || usage
fi

secret=${MCP_SECRETS:-/run/agenix/mcp-secrets.json}
if ! token=$(jq -er '.TIKHUB_API_KEY | select(type == "string" and length > 0)' "$secret" 2>/dev/null); then
  echo 'TIKHUB_API_KEY missing or unreadable in MCP secrets.' >&2
  exit 1
fi
export TIKHUB_MCP_AUTH="Bearer $token"
client=(mcporter --config "$PWD/mcporter.json")
if [[ $1 == tools ]]; then exec "${client[@]}" list "$platform" --schema; fi
exec "${client[@]}" call "$platform.$3" --args "$args" --output json
