# Private prompt library

One encrypted library feeds `/name` templates in Pi and OpenCode. The CLI and Home Manager module come from the [`enesbala5/prompt-library`](https://github.com/enesbala5/prompt-library) flake input. Framework 13 enables adapters via `modules.home.promptLibrary`. Zed can edit entries; there is no Zed prompt-library adapter.

## First use

1. After a rebuild (so `prompt-library` is on PATH), run `prompt-library edit review-diff`. This uses your authoring identity at `~/.ssh/id_ed25519`. Your key must match a recipient in [`private/agenix-rules.nix`](private/agenix-rules.nix); don't add host keys unless you intend to grant them access. The first successful edit creates `tools/prompts/private/prompts.json.age`.
2. Add `tools/prompts/private/prompts.json.age` to Git so the flake sees it. Run `nixos-rebuild-switch framework-13`, then `/reload` in Pi and reload OpenCode's configuration (`opencode reload`, or restart its server) to pick up `/review-diff`.
3. Commit and push to `origin` (`enesbala5/config`) for backup. Applying Nix doesn't push anything, and pushing doesn't update the locally installed prompts. Keep the identity recoverable separately; ciphertext alone is not restorable.

Use `prompt-library list` for names or `prompt-library remove review-diff --yes` to delete an entry. `set` / `get` / `search` are also available. For each edit or removal, switch again to install the changes and commit/push to back them up. Pull and switch on an authorized, opted-in machine to restore. Deleting an entry from the latest version does not erase it from older Git commits.

By default `prompt-library edit` uses `$PROMPT_LIBRARY_EDITOR`, then `$VISUAL`, then `$EDITOR`, then `vi`. For Zed, use `PROMPT_LIBRARY_EDITOR='zeditor --new --wait' prompt-library edit review-diff`. Check your editor's backup, history, and recovery settings first. The first lines of the scratch Markdown optionally define the description (`description: "Short label"` between `---` lines); write the prompt below. Closing without saving or a nonzero editor exit leaves the ciphertext unchanged. Keep bodies portable if sharing them: the harnesses may still interpret their own placeholders. OpenCode also executes its native shell interpolation, so only install prompts you trust.

## Files and activation

| Path | What happens |
| --- | --- |
| `tools/prompts/private/prompts.json.age` | Encrypted JSON map. The CLI updates this ciphertext; Home Manager copies it into the store as the agenix secret. |
| `$XDG_RUNTIME_DIR/agenix/prompt-library.json` | Home Manager's agenix user service decrypts after the build, on activation or user login. Mode `0400`. |
| `$XDG_RUNTIME_DIR/prompt-library/current/` | The dependent user service renders Markdown in private directories and swaps both adapters to the new generation together. A render failure keeps the previous generation; disabling the adapters removes the harness links. The private runtime directory is cleared with the user session. |
| `~/.pi/agent/private-prompts/` | Pi settings explicitly load this Home Manager-managed link. Public templates still load from `tools/pi/agent/prompts/`. |
| `$XDG_CONFIG_HOME/opencode/commands/` (normally `~/.config/opencode/commands/`) | Home Manager owns this link to OpenCode's runtime commands. If you already manage this directory, migrate it or disable the OpenCode adapter; Home Manager won't silently overwrite it. |
| `~/.config/prompt-library/config.json` | Written by Home Manager once `prompts.json.age` exists (age storage dir, identity, runtime, public dir). |

If prompts do not appear after a switch, check `systemctl --user status agenix prompt-library` and `journalctl --user -u prompt-library -b`. The package and the Nix store contain code and ciphertext only, not the generated prompts. A running harness and your local user can read them, and invoked prompts may appear in session history and reach your model provider. Don't store credentials in prompts.

Upstream package tests: clone or `nix build github:enesbala5/prompt-library#checks.x86_64-linux.package`, or run `node --test` in that repo (age tests need `agenix` and `ssh-keygen`).
