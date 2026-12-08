# Shared automation browser

One browser process, one profile, and one CDP port for agents, Playwright, and
Karakeep. It is not the interactive desk browser. The binary is the module's
`package` option; clients only use the CDP URL, so the package can be swapped
without changing units or `manage-browser`.

Everything browser-related goes through one CLI (`manage-browser`), one agent
skill (`misc/skills/browser`), and one attach point per client: harnesses run
`manage-browser mcp stdio --attach-only`, guests dial the MCP daemon. Nothing in this setup
launches a second browser or window.

| Unit | Role |
| --- | --- |
| `browser-cdp.service` | The browser, its profile (`/var/lib/browser/profile`), and the loopback DevTools port |
| `browser-cdp-proxy.service` | Optional. When `cdp.listenAddress` is not loopback, a small Python proxy exposes `listenAddress:port` to the loopback backend and rewrites the HTTP `Host` header so `host.docker.internal` works |
| `browser-mcp.service` | Playwright MCP attached with `--cdp-endpoint` only. It never launches a browser |
| `browser-recordings-share.service` | Mounts the recordings directory into Incus guests when `mcp.shareWith` is set |

Both browser units are user services. They are installed when
`modules.browser.enable` is set and stay stopped unless `autoStart` is true.
`autoStart` also turns on lingering so a headless host can bring them up at
boot. Turning the browser off always stops MCP first. Stopping MCP leaves CDP
running.

Chromium only binds DevTools to loopback (`127.0.0.1`, then `::1`).
`--remote-debugging-address` is ignored. For Docker/Karakeep, set
`cdp.listenAddress = "0.0.0.0"`: the browser listens on `127.0.0.1:(port+1)` and
`browser-cdp-proxy` forwards `0.0.0.0:port`, rewriting `Host` to loopback
(Chromium rejects hostname Host headers such as `host.docker.internal`). The
debugging port is not added to `allowedTCPPorts`. Containers on a host that
already trusts its docker bridges can use `host.docker.internal`. LAN clients
stay blocked.

## CLI

`manage-browser` calls `scripts/utilities/manage-browser.sh`:

```sh
manage-browser on
manage-browser off
manage-browser status
manage-browser restart
manage-browser logs
manage-browser url
manage-browser mcp on
manage-browser mcp off
manage-browser mcp status
manage-browser mcp restart
manage-browser mcp logs
manage-browser mcp stdio
```

| Command | Effect |
| --- | --- |
| `on` | Start CDP. Leave MCP as it was. |
| `off` | Stop MCP (if installed), then CDP. |
| `url` | Start CDP if needed, then print only the CDP URL on stdout (progress goes to stderr), for scripts. |
| `mcp on` | Start CDP if needed, wait until `/json/version` answers, then start MCP. |
| `mcp off` | Stop MCP. CDP stays up for Karakeep and other CDP clients. |
| `mcp stdio [--attach-only]` | Serve Playwright MCP over stdio. Without the flag, start CDP first; with it, leave CDP startup to the caller. Stdout is the JSON-RPC channel, and remaining arguments go to `@playwright/mcp`. Defaults come from `manage.conf`. |
| `restart` | Restart CDP. If MCP was active, start it again after CDP answers. |

`mcp stdio` needs no systemd unit: a host with `mcp.enable = false` can still
have harnesses attach. `manage-browser on` is idempotent, so concurrent clients
all land in the same window.

Headed hosts (`cdp.headless = false`) import the Hyprland session in
`manage-browser on`, the same way Sunshine does. Run that command from a
terminal inside the session. The unit forces `--ozone-platform=wayland` and does
not pass `DISPLAY` (Helium's auto ozone hint otherwise picks X11 and crashes).
Headless hosts skip the session import. The headed launcher registers a Hyprland rule before opening the window. It
opens directly on `cdp.workspace` (default 11) without taking focus or switching
workspaces. The rule matches the automation-only app ID `helium-automation`.

## Hosts

`framework-13` is on demand: CDP `127.0.0.1:9333`, headed, nothing starts at
login. `home-server` starts CDP proxy `0.0.0.0:9222` (browser backend
`127.0.0.1:9223`) and MCP `10.0.100.1:8931` at boot. Guests keep using
`http://10.0.100.1:8931/mcp`.

Harness clients (`pi`, Cursor, Zed, OpenCode) register the same stdio command,
`/etc/profiles/per-user/e/bin/manage-browser mcp stdio --attach-only`, from
`misc/mcp/mcp.json`. Pi connects to enabled MCP servers at session startup even
with deferred tools. Attach-only keeps that connection from opening Helium;
run `manage-browser on` before the first browser tool call on `framework-13`.
Guests get the HTTP daemon URL instead, written by
`tools/incus/configure-browser-mcp.sh`. Catalog sync into the guests does not
replace that entry: `playwright` and `helium-browser` stay owned by that script.

Karakeep should drop its Chrome sidecar and set:

```text
BROWSER_WEB_URL=http://host.docker.internal:9222
```

On Linux Docker, the Karakeep service also needs:

```yaml
extra_hosts:
  - host.docker.internal:host-gateway
```

That service is configured in Coolify, not in this repository. The host firewall
must trust `docker0` / `br-*` (Garage already does this on `home-server`).

## Desk browser

The interactive browser on `framework-13` is unchanged. Do not point it at this
profile or port.
