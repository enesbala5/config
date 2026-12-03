#!/usr/bin/env bash
# Back-compat wrapper. The automation browser is browser-cdp.service.
# Prefer: manage-browser on
set -euo pipefail

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
port="${PLAYWRIGHT_AGENT_CDP_PORT:-}"
if [[ -z "$port" && -f /etc/browser/manage.conf ]]; then
  while IFS='=' read -r key value; do
    [[ "$key" == CDP_PORT ]] && port="$value"
  done < /etc/browser/manage.conf
fi
port="${port:-9333}"

"$here/../utilities/manage-browser.sh" on >&2
printf 'http://127.0.0.1:%s\n' "$port"
