---
name: helium-browser
description: "Drive the home-server automation browser over Playwright MCP and attach traces or video."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux]
metadata:
  hermes:
    tags: [Browser, Playwright, Testing]
    related_skills: [openhands]
---

# Automation browser testing

Browser checks run on the **home-server host**, not inside this VM. Hyprland is not involved. The shared automation browser is headless, on its own profile (`/var/lib/browser/profile`), not the desk browser profile. The host starts it at boot; operators bounce it with `manage-browser`.

## Endpoint

The host Playwright MCP server is registered in this guest as `playwright`:

`http://10.0.100.1:8931/mcp`

Use those tools (`browser_navigate`, `browser_snapshot`, `browser_click`, …). Do not start a browser inside the guest.

One browser is shared by Hermes and OpenHands. Do not leave a session running while the other agent is testing.

## Hermes-side

The guest config keeps `agent.disabled_toolsets: [browser]`, so Hermes registers no browser tools of its own — the Playwright MCP tools are the only browser surface, and nothing here needs a local Chromium. `browser.backend: "off"` is pinned as well: it drops the Browser Use CLI driver (and the notice Hermes prints when that CLI is missing, which it is — the guest installer runs with `--skip-browser`). Do not reach for `browser_exec`; use the MCP tools above.

`tools/incus/configure-browser-mcp.sh hermes` writes the MCP server, the backend pin and the disabled toolset, and `hermes-vm-manage.sh start` re-runs it, so the config survives a VM rebuild.

## Visual evidence

Prefer the browser screenshot tool and existing test video/trace artifacts.
For local desktop/window screenshots use `hypruse screenshot`; for desktop
video see sibling `screenrecord/SKILL.md`. That CLI needs a live Hyprland
session and does not record this headless host browser from inside the VM.
Without an MCP-integrated agent, the same browser tools can be called through
ordinary HTTP; see `references/http-client.md`.

## Recordings

Traces, webm video, and auto-named screenshots land in:

`/var/lib/browser/recordings`

That path is the same on the host and in this guest when the recordings disk is attached. After a check, attach the newest `.webm` or `trace.zip` to the GitHub PR, or hand the file to Hermes so it can be sent on. Open a trace locally with `npx playwright show-trace <file>`.

`/etc/browser.env` repeats the URL and the recordings path.
