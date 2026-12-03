#!/usr/bin/env bash
# Playwright MCP client for the shared automation browser.
# The browser itself is browser-cdp.service (manage-browser on).
set -euo pipefail

ENDPOINT="${PLAYWRIGHT_MCP_CDP_ENDPOINT:-http://127.0.0.1:9333}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

"$SCRIPT_DIR/../utilities/manage-browser.sh" on >&2

exec npx -y @playwright/mcp@latest --cdp-endpoint="$ENDPOINT" "$@"
