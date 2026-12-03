# Grok Build CLI

Version-controlled source of truth for the parts of `~/.grok` that are worth
keeping. Everything else under `~/.grok` (auth, sessions, memory, debug logs)
is runtime state and is not managed here.

## Layout

```text
tools/grok/
├── config.toml          # ~/.grok/config.toml (symlinked)
├── keybindings.toml     # ~/.grok/keybindings.toml (symlinked)
└── README.md
```

Home Manager (`nix/nixos/modules/home/programs/grok/build/cli/default.nix`)
creates out-of-store symlinks when `modules.home.grok.build.cli.enable` is
true. Edits in this directory apply immediately; rebuild only when adding or
changing managed paths.

## Keybindings (Pi-aligned)

Custom keys require `[features] keybindings = true` in `config.toml` (daemon
route). Grok reads `keybindings.toml` at launch — restart `agent` after edits.

| Action | Chord | Notes |
| --- | --- | --- |
| Model picker | `Ctrl+/` | Same as Pi `app.model.select`. Needs Kitty keyboard protocol in some terminals (`/doctor`). On the agent dashboard the same chord toggles search. |
| Rewind | Esc Esc | Built-in (idle, empty prompt). Not rebindable. |
| Effort | `/effort` | No keybinding action exists; Pi’s `Ctrl+Shift+/` cannot open the effort menu. Use `/effort`, the command palette, or the effort step in the model picker. |

## Apply and verify

1. If `~/.grok/config.toml` (or `keybindings.toml`) already exists as a
   regular file, rename or remove it so Home Manager can place the symlink:
   `mv ~/.grok/config.toml ~/.grok/config.toml.bak`
2. Rebuild/switch home (normal NixOS / Home Manager switch).
3. Restart `agent` so Grok rereads config and keybindings.
4. Check `/doctor` for keybindings feature / file errors.
5. On the agent screen with the prompt unfocused, `Ctrl+/` should open the
   model picker. Esc Esc with an empty prompt should still open rewind.
