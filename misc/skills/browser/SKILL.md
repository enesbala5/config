---
name: browser
description: Browser automation over the shared automation browser — attach, never launch. Use whenever the user says browser, helium, or playwright, or asks to navigate, click, fill a form, screenshot, scrape, or run a browser check.
---

# Browser automation

One browser, one profile, one CDP port, one CLI: `manage-browser`. The browser
is `browser-cdp.service` from `nix/nixos/modules/browser/`; that module's
`README.md` is the authority on units and options.

**Attach; never launch.** `chromium.launch()`, a bare `npx @playwright/mcp` with
no `--cdp-endpoint`, `--isolated`, or a headed `playwright test` opens a second
window on a second profile. If the browser is down, `manage-browser on` brings
back the same one.

## One CLI

| Command | Effect |
|---|---|
| `manage-browser on` / `off` / `restart` | CDP unit. `off` stops MCP first; `restart` restores MCP if it was active. |
| `manage-browser status` / `logs` | Unit state / journal |
| `manage-browser url` | Start if needed, then print **only** the CDP URL (safe inside `$(...)`; progress goes to stderr) |
| `manage-browser mcp on` / `off` / `status` / `restart` / `logs` | Shared MCP daemon, attached over CDP |
| `manage-browser mcp stdio [--attach-only]` | Serve Playwright MCP over stdio. Harnesses pass `--attach-only` so connecting does not start CDP; without the flag the command starts CDP. Other arguments go to `@playwright/mcp`. |

`manage-browser on` is idempotent. `mcp off` leaves CDP up for other CDP clients.

## Hosts

| Host | Browser | Client endpoint |
|---|---|---|
| `framework-13` | Headed, on demand, window parked on **workspace 11** | CDP `http://127.0.0.1:9333`; MCP via `manage-browser mcp stdio --attach-only`, or the daemon at `http://127.0.0.1:8931/mcp` after `manage-browser mcp on` |
| `home-server` | Headless, starts at boot | CDP `host.docker.internal:9222` from containers; MCP `http://10.0.100.1:8931/mcp` |
| Incus guests | None locally | MCP `http://10.0.100.1:8931/mcp` only — see [`references/http-client.md`](references/http-client.md) |

Pages open as **tabs in that one window**. On `framework-13` it lives on
workspace 11; go there, or find it with `hypruse desktop`. Use `127.0.0.1`, not
`localhost` (IPv6).

## MCP

On `framework-13`, **run `manage-browser on` before the first Playwright tool call**
for a browser task. Pi connects to MCP at startup, but the attach-only server
leaves the browser off until this command. In Pi, use `tool_search` to load
Playwright tools such as `browser_navigate` and `browser_snapshot`. `/skill:browser`
loads these instructions; submit it with the task, e.g. `/skill:browser test my login page`.
If MCP tools are unavailable, use the CDP script below. Never launch a second browser.

## Desktop browser

The interactive desk browser is separate and is not part of this workflow. On
`framework-13` it is Super+H or the Helium menu entry, both of which already
expose CDP 9222. Touch it only when the user explicitly asks for their logged-in
session.

## Scripts

Install `playwright-core` once (no browser download):

```bash
mkdir -p /tmp/playwright-cdp && cd /tmp/playwright-cdp
npm init -y >/dev/null && npm install playwright-core
```

```bash
cd /tmp/playwright-cdp && CDP="$(manage-browser url)" node -e '
const { chromium } = require("playwright-core");
(async () => {
  const browser = await chromium.connectOverCDP(process.env.CDP);
  const context = browser.contexts()[0] || await browser.newContext();
  const page = context.pages()[0] || await context.newPage();
  await page.goto("https://example.com", { waitUntil: "domcontentloaded", timeout: 15000 });
  await page.screenshot({ path: "/tmp/playwright-cdp.png" });
  await browser.close();
})().catch((err) => { console.error(err); process.exit(1); });
'
```

`browser.close()` disconnects Playwright. It does not quit the automation
browser.

Common actions:

```js
await page.goto(url, { waitUntil: "domcontentloaded", timeout: 15000 });
await page.click("button.submit");
await page.fill("input[name=email]", "user@example.com");
await page.keyboard.press("Enter");
await page.screenshot({ path: "/tmp/shot.png", fullPage: true });
const title = await page.evaluate(() => document.title);
```

Avoid `waitUntil: "networkidle"` on heavy sites. List tabs with
`context.pages()`; `context.newPage()` opens a tab in the agent window, not a new
window. Find a tab by URL: `pages().find(p => p.url().includes("..."))`.
Write one-off scripts to `/tmp/playwright-test-*.js`, never into a git repo.

## Isolated Playwright Test

Only when a clean test browser is genuinely needed, not for agent work. There is
no local Chromium on purpose: `PLAYWRIGHT_BROWSERS_PATH` points at an empty
directory, so a launch fails fast and only CDP attachment works. For isolated
runs, pass `launchOptions.executablePath = process.env.PLAYWRIGHT_MCP_EXECUTABLE_PATH`
(Helium), or attach the test context over CDP.

## Visual evidence

`page.screenshot(...)` / `locator.screenshot(...)` for pages and elements;
`hypruse screenshot --window ADDR` for desktop or window images; sibling
`screenrecord/SKILL.md` for video. Traces, webm, and screenshots written by the
MCP daemon land in `mcp.recordingsPath` (`/var/lib/browser/recordings`), the path
guests see too. Playwright `recordVideo` must be set when creating a context; it
cannot be enabled on an existing CDP context.

## Troubleshooting

- CDP down → `manage-browser on`; confirm with `manage-browser status` and
  `ss -tlnp | grep 9333`.
- MCP tools missing → the client spawns `manage-browser mcp stdio --attach-only`; it needs
  `npx` on PATH (the `manage-browser` wrapper adds `nodejs`). Restart the client
  after editing `misc/mcp/mcp.json`.
- Window gone → `manage-browser on` starts it and parks it on workspace 11 again.
- Daemon stuck → `manage-browser mcp restart`, then `manage-browser mcp logs`.
- Guest cannot reach MCP → host service must be up; the guest reads
  `BROWSER_MCP_URL` from `/etc/browser.env`. Do not open ports or add credentials.
