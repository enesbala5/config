# Herdr

Terminal workspace manager for AI coding agents. This directory is the
version-controlled source of truth for the parts of `~/.config/herdr` that are
worth keeping; everything else there is runtime state.

## Layout

```
tools/herdr/
├── config.toml                     # ~/.config/herdr/config.toml (symlinked)
├── desktop/
│   ├── keys.json                   # ~/.config/herdr-app/keys.json (symlinked)
│   ├── project-icons/              # directory-to-icon map and artwork (symlinked)
│   └── mods/                          # desktop mod overrides; launcher re-copies each after start
│       ├── toast/                     # notify() toast content (host owns chrome)
│       ├── agents-list/               # agents list: two-row title / workspace·worktree
│       ├── layout-controls/           # sidebar modes, side pane, footer and scroll controls
│       ├── picker/                    # Go to: session titles, icons, status and shared state age
│       └── spaces-with-worktrees/     # spaces list with nested git worktrees
├── herdr-t3-worktrees/              # published desktop layout and mods (submodule)
├── integrations/
│   └── cursor/                     # Cursor → herdr-core OSC 7501 bridge
│       ├── desktop-status.sh       # ~/.cursor/herdr-desktop-status.sh
│       ├── hooks.json              # ~/.cursor/hooks.json (desktop hosts)
│       └── README.md
├── plugins/
│   ├── auto-title/config.env       # ~/.config/herdr-auto-title/config.env (symlinked)
│   ├── herdr-bar/config.json       # ~/.config/herdr/plugins/config/herdr-bar/config.json (symlinked)
│   ├── ovis/env                    # ~/.config/herdr/plugins/config/devswha.ovis/env (symlinked)
│   └── agent-head/                 # local plugin: leading glyph + tab title
│       ├── herdr-plugin.toml
│       ├── run.sh
│       └── head.js
└── README.md
```

## Published layout (submodule)

`tools/herdr/herdr-t3-worktrees/` is a git submodule pointing at the
public [enesbala5/herdr-t3-worktrees](https://github.com/enesbala5/herdr-t3-worktrees)
repo (topic `herdr-layout`). It is the single source of truth for the desktop
mods and the T3 worktrees layout: `desktop.nix` copies mods from
`tools/herdr/herdr-t3-worktrees/mods/` and symlinks
`~/.config/herdr-app/layouts/herdr-t3-worktrees.{json,svg}` from it. The
gallery repo's `keys.json` is only a shareable snippet; this repo's
`desktop/keys.json` is the full personal keymap and binds the gallery's
`t3-picker` (Go to) and `t3-palette` (commands).

The rebuild script runs `git submodule update --init --recursive` first, so a
rebuild uses the exact revision recorded here. To pull the newest published
gallery revision into this config:

```sh
git -C ~/config submodule update --remote tools/herdr/herdr-t3-worktrees
git -C ~/config add tools/herdr/herdr-t3-worktrees
```

Then commit the pointer change with the rest of your config work. The older
`desktop/mods/` folder is legacy and no longer the source for those mods.

Home-manager (`nix/nixos/modules/home/programs/herdr/`, enabled per host)
symlinks `config.toml`, `plugins/auto-title/config.env`,
`plugins/herdr-bar/config.json`, `plugins/ovis/env`, and (when desktop is
on) `desktop/keys.json` plus the Cursor desktop bridge
(`integrations/cursor/`) into place. It does **not** touch the rest of
`~/.config/herdr` or `~/.config/herdr-app`, because those apps write their
own state there (`plugins.json`, sockets, logs, `session.json`, mods).
When desktop is on, the Herdr Desktop launcher wraps `herdr-app` so it
re-copies every folder under `tools/herdr/herdr-t3-worktrees/mods/` into
`~/.config/herdr-app/mods/<name>/` after start (Herdr restores shipped
mods every launch).

The desktop Go to picker (Ctrl+Shift+P / Ctrl+Alt+P) shows agent tabs first, ordered
by status (needs you, finished, working, idle) and then by the latest state
change from the Agents pane. Other tabs, spaces and creation actions follow.
Named tabs keep their names; unnamed tabs show session titles. Agent rows keep
their program, state age and sub-agent count, and use the same workspace icon
as the Spaces sidebar. Search matches titles, workspace names, programs and
status labels. Ctrl+P opens the command palette, which shares the picker’s
translucent frame, search bar, row styles and keyboard hints. Run
`node --test tools/herdr/desktop/tests/picker.test.mjs`.

T3 Worktrees notifications stack below the tab bar at the top right. Agent
alerts show the emitting program's icon, space artwork and tab; click the alert
to jump to the agent, or × to dismiss it. The rail disappears when empty.

### Desktop project icons

The T3 Worktrees Spaces and Inbox sidebars match the repository directory basename (or
the space's current folder basename when Git metadata is unavailable), not the
space label or hostname. Edit `desktop/project-icons/map.json` to add a match.
The Desktop client uses its own artwork for local and remote spaces, including
`home-server`; the headless core and separate Herdr TUI do not render it.

### Desktop worktree visibility

In the combined Spaces list, a repository space with linked worktrees has a
chevron after its branch label. Click **›** to show all its worktrees, including
clean ones; click **⌄** to restore the default visibility rules (closed worktrees
only when dirty or containing a live agent). Open worktree spaces remain visible
in either mode. The toggle affects only that parent space and resets to the
filtered default when the view is recreated. Its tooltip describes the next action.

Alt+1–9 selects the active tab. Ctrl+1–9 selects a space. In the
`herdr-t3-worktrees` layout, Ctrl+1–9 selects only primary/non-worktree
spaces, in sidebar order; linked worktree spaces do not consume numbers (even
when their parent space is absent). Worktrees remain clickable and available in
the picker. Compact worktree rows show ↳ rather than a shortcut number.
Open worktree rows use 12px text (1px smaller) at 90% opacity; closed ghost rows
use 12px text at 30% opacity. Holding Ctrl to replace primary-space icons with
numbers still requires native modifier-state support: sidebar mods are outside
the focused terminal's keyboard event path.

## New-machine setup

Plugin registration is **runtime state in `~/.config/herdr/plugins.json`**, not
Nix-managed, because Herdr rewrites that file.

- **Agent Head** (local plugin) is linked automatically by a home-manager
  activation (`home.activation.herdrLinkAgentHead` in
  `nix/nixos/modules/home/programs/herdr/plugins.nix`). It is idempotent — it skips
  when `local.agent-head` is already in `plugins.json`, and it never fails the
  activation — so a fresh machine gets it on the first `home-manager switch`.
  Nothing to run by hand.
- **Auto Title** is installed from GitHub (network + Go build) and stays a
  manual, one-time step per machine:

```sh
herdr plugin install kryptamine/herdr-auto-title --yes

herdr plugin list          # verify it is present and enabled
```

The installed checkout is patched so a tab with an agent leads its title with
that agent's Herdr Agent Icons mark. Copy
`plugins/auto-title/agenticon.go` to `internal/resolver/agenticon.go` and, in
`nameTab` after `Resolve`, set `decision.Name = logo + decision.Name` when
`resolver.AgentLogo(tab.Context)` is non-empty. `herdr plugin update` rebuilds
from upstream and drops both edits. Rebuild with
`go build -o herdr-auto-title ./cmd/herdr-auto-title`, then
`herdr plugin action invoke restart --plugin herdr.auto-title`.

- **Bar** ([jeffarese/herdr-bar](https://github.com/jeffarese/herdr-bar)) is
  installed from GitHub. The install downloads a prebuilt binary and falls
  back to `cargo` only if that download fails. Settings are
  `plugins/herdr-bar/config.json`. Keybinds in `config.toml`: `prefix+k` opens
  everything (`herdr-bar.open`); `ctrl+p` opens `%` panes and `ctrl+alt+p`
  opens `@` agents, via `plugins/herdr-bar/open.sh` (one config cannot hold
  two scopes). Kitty maps physical Ctrl+Shift+P to that Ctrl+Alt+P sequence.
  Kitty also owns Ctrl+Tab and Ctrl+Shift+Tab, so it forwards them as CSI-u
  (`\x1b[9;5u`, `\x1b[9;6u`) and Herdr binds those to next / previous tab.
  Kitty's own tabs stay on Ctrl+Shift+Left / Ctrl+Shift+Right.
  Ctrl+T creates a tab and Ctrl+W closes one. Kitty does not bind those.
  While Auto Title is enabled, Bar
  skips its own automatic tab renames.

```sh
herdr plugin install jeffarese/herdr-bar --yes
```

If you ever had the old spinner plugin, drop it — `$head` superseded it:

```sh
herdr plugin uninstall hasuwini77.spinner   # only if `herdr plugin list` shows it
```

Reload config after edits:

```sh
herdr config check && herdr server reload-config
```

Prerequisites on the machine: `go` (Auto Title), `node` (Agent Head).

## Sidebar agents panel

`config.toml` renders each agent as two lines:

```
⣾ pi - config          # $head = state glyph + tab title (no separator)
  [logo] pi · config   # $vendor = icon + agent name, then workspace
```

`$head` is a single custom token written by the local **Agent Head** plugin:

- one token means Herdr inserts no ` · ` separator between glyph and title
  (its separator is hardcoded in `src/ui/sidebar/tokens.rs`; only the built-in
  `state_icon` gets a bare space);
- `working` animates a braille spinner, everything else is a static glyph:
  `✓` done, `○` idle, `×` blocked, `·` unknown;
- `rules` in `config.toml` tint the token per state. The tint covers the title
  too; delete the `rules` list for a neutral title (the glyph shape still
  distinguishes states).

Agent Head is a detached daemon (Herdr startup hooks are one-shot, not
supervised). It refreshes each token with a TTL, so if it dies the glyph
expires instead of freezing, and the next Herdr start relaunches it. Restart it
by hand with:

```sh
herdr plugin action invoke restart --plugin local.agent-head
```

Tunables (spinner frames, intervals, static glyphs, disable) live in
`$HERDR_PLUGIN_CONFIG_DIR/config.json`; see `DEFAULTS` in
`plugins/agent-head/head.js`.

## Clients

The TUI and the desktop app do not share sessions. Checked against upstream
[herdr-app#306](https://github.com/herdrdev/herdr-app/issues/306) and the two
config directories: the TUI uses `~/.config/herdr` (this `config.toml`, the
plugins, `herdr.sock`). `herdr-core` uses `~/.config/herdr-core/config.toml`
and its own socket under `$XDG_RUNTIME_DIR/herdr-core/`. Agent Head, Auto
Title, Bar, and `config.toml` apply to the TUI. herdr-gpui is a client of the
TUI daemon, so it sees those sessions. The desktop app sees core sessions.

| Piece | Version | Where |
| --- | --- | --- |
| TUI `herdr` | 0.9.5 | `nixpkgs-herdr` (cache.nixos.org). Latest release. The flake's master is newer and is not cached. |
| `herdr-core` / `hc` | 0.1.23 | Release tarball; supports OSC 7577 program resume. |
| `herdr-app` | 0.1.21 | Release tarball. |
| herdr-gpui | pinned flake | `modules.home.herdr.gpui` |
| Ovis | 0.4.22 | `modules.home.herdr.mobile.enable` |

`modules.home.herdr.core.enable` installs `herdr-core` / `hc` alone, for
hosts that need headless terminals. `hc` starts and supervises the core with
transient systemd units, so no service is declared. `modules.home.herdr.desktop.enable`
implies core, installs the desktop app, and symlinks `desktop/keys.json`. Those keys mirror the TUI's prefix-free
chords: Ctrl+T / Ctrl+W for new / close tab, Ctrl+Tab family for tab
cycling, Ctrl+B to toggle the sidebar, Ctrl+Shift+P / Ctrl+Alt+P for Go to,
Ctrl+P for the command palette. Ctrl+Alt+Up / Down use
`layout-controls.top` / `layout-controls.bottom` in the t3 layouts: scroll
Herdr's active terminal to the start / end and forward the same key to its
program. Forwarding uses native in-process `send:` actions, not an `hc`
subprocess per keypress; the host scroll is queued afterward because native
input resets host scrollback to the bottom. Pi maps these to `tui.altScreen.top` / `tui.altScreen.bottom`, so
fullscreen transcripts jump to the first / latest message too. Pi no longer
binds Ctrl+End. Other programs also receive Ctrl+Alt+Up / Down. Ctrl+W steals readline word-delete inside panes
(same tradeoff as the TUI). `framework-13` enables desktop (gpui off);
`home-server` enables core only, with the TUI.

### Desktop session restore

Core 0.1.23 can restore a kept pane's program after a reboot when the
program registers a resume command via OSC 7577. Pi supports this and
reopens the exact session. Start a fresh Pi process in a pane created by
the upgraded core so it can register before rebooting. Grok's manual
`--resume <id>` does not by itself enable automatic restore.

### Desktop Agents sidebar (Cursor)

Desktop only lists agents that emit OSC 7501. Cursor CLI does not, so tabs
started from **+ → Cursor** stay invisible in the Agents panel while the TUI
still detects them. Cursor hooks also have no controlling tty, so a bare
`printf > /dev/tty` never reaches the pane. `integrations/cursor/` resolves
the pane pts via `hc get $HC_TERMINAL_ID` and writes OSC 7501 there. Details:
`integrations/cursor/README.md`.

## Phone

Ovis is disabled on `framework-13` (`modules.home.herdr.mobile.enable = false`).
Disabling the module removes its managed configuration/activation on rebuild; it
is not a plugin uninstall and does not stop a previously installed process or
remove its Tailscale Serve mapping. Existing runtime state is left intact.
App previews now use the independent `scripts/utilities/network-serve` utility;
see the root README. The setup below is optional, for hosts explicitly enabling
Ovis, not the current Framework setup.

Ovis ([devswha/ovis](https://github.com/devswha/ovis)) follows the TUI
(`OVIS_RUNTIME=herdr` in `plugins/ovis/env`). The desktop app's core is a
different socket, and this config does not use it.

The relay stays off (`OVIS_TAILSCALE_SERVE_ONLY=1`). Anonymous usage counts
are off (`OVIS_TELEMETRY=0`). Ovis binds `127.0.0.1:7317`. The phone reaches
it through Tailscale, which is already on `framework-13` and `home-server`.
This module does not run `tailscale serve`: on `home-server`, :443 is Caddy's.

A new machine still runs the install once. Home-manager does it on activation
when `devswha.ovis` is missing from `plugins.json`. By hand:

```sh
herdr plugin install devswha/ovis --yes
```

`bun` is on the profile. Open http://127.0.0.1:7317. For the phone, once, on
a machine whose Tailscale HTTPS port is free:

```sh
tailscale serve --bg --https=443 http://127.0.0.1:7317
```

Then scan the QR under Settings → Phone & devices. Do not turn on the Ovis
relay.
