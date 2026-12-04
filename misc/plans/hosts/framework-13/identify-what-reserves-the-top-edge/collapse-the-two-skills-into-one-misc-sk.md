# Plan: Give manage-browser the missing verbs so it is ...

- Status: draft
- Created: 2026-12-04T03:11:47.693Z
- Project: `/home/e/config`

## Steps

- [ ] 1. Give manage-browser the missing verbs so it is ...
- [ ] 2. Scripts/browser/ and repoint every consumer.
- [ ] 3. Collapse the two skills into one.
- [ ] 4. Fix references to the deleted skills and scripts:
- [ ] 5. Make "attach, don't launch" enforceable.
- [ ] 6. Document the one surface
- [ ] 7. Extend the tests and verify.
- [ ] 8. Harness entry shape:
- [ ] 9. Hard guard (step 5):

## Plan

Read everything relevant: both `scripts/browser/*.sh` (both are 10-line shims over `manage-browser.sh`), the module, the test suite, `modules.home.commands` (so `manage-browser` is a profile bin at `/etc/profiles/per-user/e/bin/manage-browser`), and `mcp-sync.mjs`.

**What the two scripts actually contain**

- `playwright-mcp.sh` — 3 lines of substance: `manage-browser.sh on >&2`, then `exec npx -y @playwright/mcp@latest --cdp-endpoint=http://127.0.0.1:9333 "$@"`. It exists only because harnesses need a stdio command that boots CDP first.
- `playwright-helium.sh` — same `on` call, then prints `http://127.0.0.1:<port>`. Pure back-compat; nothing calls it (Super+H and `helium.desktop` call `helium` directly).
- `helium-cdp.sh` — the only real one, and it's the *desk* browser launcher, already made redundant by `helium.desktop` / Super+H passing `--remote-debugging-port=9222`.

So `scripts/browser/` can go entirely — but only if `manage-browser` takes over the two jobs those shims do: "start CDP then attach stdio" and "print the CDP URL".

Plan:

1. **Give `manage-browser` the missing verbs so it is the only browser entry point.** In `scripts/utilities/manage-browser.sh` add:
   - `url` — ensure `on`, print only the CDP URL on stdout (replaces `playwright-helium.sh`).
   - `mcp stdio` — ensure `on`, then `exec npx -y @playwright/mcp@<pinned> --cdp-endpoint=http://127.0.0.1:$CDP_BACKEND_PORT --caps=… --output-dir=… --save-session --viewport-size=… "$@"` (replaces `playwright-mcp.sh`).
   Read the new values from `/etc/browser/manage.conf` (`MCP_PACKAGE`, `MCP_CAPS`, `MCP_OUTPUT_DIR`, `MCP_VIEWPORT`) so the nix module stays the single source and the stdio and daemon paths stop drifting (`@latest` vs pinned, and today's stdio path silently loses `--output-dir`, so traces/screenshots land nowhere useful).
   **Hard requirement:** in `mcp stdio` mode every human-readable line goes to **stderr** — stdout is the JSON-RPC channel. Today that's done with `on >&2`; the new code must redirect `browser_on` the same way, plus a clean stderr error if `npx` is not on PATH. *Risk:* a stray `printf` on stdout silently corrupts the MCP handshake — this is the one step to test by hand.

2. **Delete `scripts/browser/` and repoint every consumer.** Remove `playwright-mcp.sh`, `playwright-helium.sh`, `helium-cdp.sh`, and the three `writeShellScriptBin` wrappers in `nix/nixos/hosts/framework-13/home/programs/playwright/default.nix` (keep `nodejs` + `pkgs.playwright-driver.browsers` + the `PLAYWRIGHT_*` env). Change the canonical `playwright` entry in `misc/mcp/mcp.json` to `{"command": "/etc/profiles/per-user/e/bin/manage-browser", "args": ["mcp", "stdio"]}` — same absolute-path style as the `DbFlux`/`hypruse` entries, and `data.username = "e"` on every host so the path is stable; on home-server the same entry attaches to the headless browser, which is correct. Add `runtimeInputs = [ pkgs.nodejs ]` to the `manage-browser` command entries in `nix/nixos/hosts/framework-13/home/default.nix` and `nix/nixos/hosts/home-server/home/default.nix` so `npx` resolves even when a harness spawns with a minimal PATH. Run `node scripts/utilities/mcp-sync.mjs` (rewrites `~/.pi/agent/mcp.json`, `~/.cursor/mcp.json`, `~/.config/zed/settings.json`; opencode picks it up at eval). Desk-browser docs become "Super+H / the Helium menu entry", which already expose CDP 9222. *Risk:* any shell history or doc still calling `helium-cdp` breaks — nothing in the repo does; the `manage-browser mcp stdio` path must be verified against each of pi / Cursor / Zed / opencode separately (opencode only after a rebuild).

3. **Collapse the two skills into one.** New `misc/skills/browser/SKILL.md` (name `browser`, description leading with "playwright", "CDP", "browser automation" for `find-skills` routing): one table of `manage-browser` verbs including `url` and `mcp stdio`, one "hosts" section (framework-13 headed ws 11 / home-server headless, `http://10.0.100.1:8931/mcp` from guests), one hard rule "attach only, never launch", then common actions, isolated Playwright Test, troubleshooting. Move `helium-browser/references/http-client.md` to `browser/references/http-client.md` verbatim; delete `misc/skills/playwright/` and `misc/skills/helium-browser/`. *Why:* `agent-vm-manage.sh` pushes all of `misc/skills/` into guests, so today a guest receives two contradictory browser skills; one file with a hosts table fixes that and gives a single `/skill:browser`.

4. **Fix references to the deleted skills and scripts:** `misc/skills/screenrecord/SKILL.md` lines 20 and 25, `hypr/hyprland/modules/windows/init.lua:7-10` (still names `playwright-helium.sh`), comments at `tools/incus/agent-vm-manage.sh:155` and `tools/incus/hermes-vm-manage.sh:201`, and `misc/skills/manage-guide/reference/md-tooling.md:59` if it names the old skill. *Risk:* stale refs only.

5. **Make "attach, don't launch" enforceable.** Add `misc/rules/general/browser-attach.mdc` (alwaysApply; mirrors into Cursor): never `chromium.launch()`, never bare `npx @playwright/mcp`, never `--isolated`, pages are tabs in the ws-11 window, desk browser only when explicitly asked. Add one line to `~/.pi/agent/AGENTS.md`. Optional hard guard: point `PLAYWRIGHT_BROWSERS_PATH` at an empty dir in `programs/playwright/default.nix` so a stray launch fails fast and only `connectOverCDP` works — costs isolated `playwright test` unless `executablePath` is set explicitly. *Risk:* advisory only for harnesses that ignore rules; the path guard is real but blunt.

6. **Document the one surface** in `nix/nixos/modules/browser/README.md`: one CLI (`manage-browser`, now including `url` and `mcp stdio`), one skill (`browser`), one MCP entry (`manage-browser mcp stdio` on framework-13; `http://<host>:8931/mcp` from guests), and note that `mcp stdio` is the on-demand path while `mcp on` runs the shared daemon. *Risk:* docs drift — keep the README the only prose source and let the skill point at it.

7. **Extend the tests and verify.** In `scripts/utilities/tests/manage-browser.test.mjs` add: a mock `npx` in the fixture PATH asserting `mcp stdio` starts CDP first and execs `@playwright/mcp` with `--cdp-endpoint` (and nothing on stdout), and a `url` test asserting only the URL prints. Then `node --test scripts/utilities/tests/manage-browser.test.mjs`; `manage-browser url`, `manage-browser mcp on`, `manage-browser status`; `nixos-rebuild dry-activate` on framework-13; `mcp-sync.mjs --check`; and one real poke — call `browser_navigate` from pi and confirm the page opens as a **tab in the existing ws-11 window**, not a new window or profile.

Files modified: `scripts/utilities/manage-browser.sh`, `scripts/utilities/tests/manage-browser.test.mjs`, `scripts/browser/` (deleted), `misc/mcp/mcp.json`, `misc/skills/browser/{SKILL.md,references/http-client.md}` (new), `misc/skills/playwright/` + `misc/skills/helium-browser/` (deleted), `misc/skills/screenrecord/SKILL.md`, `misc/rules/general/browser-attach.mdc` (new), `hypr/hyprland/modules/windows/init.lua`, `nix/nixos/modules/browser/{default.nix,README.md}` (conf keys + docs), `nix/nixos/hosts/framework-13/home/programs/playwright/default.nix`, `nix/nixos/hosts/{framework-13,home-server}/home/default.nix`, `tools/incus/{agent,hermes}-vm-manage.sh` (comments), `~/.pi/agent/AGENTS.md`, and the mcp-sync outputs (`~/.pi/agent/mcp.json`, `~/.cursor/mcp.json`, `tools/zed/settings.json`).

Two open decisions before I execute:

1. **Harness entry shape:** `manage-browser mcp stdio` (on-demand, per-harness npx, works even if the 8931 daemon is off — recommended, and what step 2 assumes) vs. `url: http://127.0.0.1:8931/mcp` (single shared MCP session, but you must run `manage-browser mcp on` before starting a session or the tools fail to connect).
2. **Hard guard (step 5):** include the empty `PLAYWRIGHT_BROWSERS_PATH` guard, or rules-only?
