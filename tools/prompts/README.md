# Private prompt library

One encrypted library feeds `/name` templates in Pi and OpenCode. The CLI and Home Manager module come from the [`enesbala5/prompt-library`](https://github.com/enesbala5/prompt-library) flake input. Framework 13 enables adapters via `modules.home.promptLibrary`. Zed can edit entries; there is no Zed prompt-library adapter.

## First use

1. Apply the Home Manager configuration once to install the CLI, adapter links, and user service.
2. Run `prompt-library edit review-diff`. The first save creates `tools/prompts/private/prompts.json.age`. The CLI and user service use `~/.ssh/id_ed25519`; it must match a recipient in [`private/agenix-rules.nix`](private/agenix-rules.nix) and work unattended for automatic rendering.
3. Wait for the render (the service checks for changes once a second), then run `/reload` in Pi and reload OpenCode's configuration (`opencode reload`, or restart its server). Edits and removals do not need a rebuild.

Use `prompt-library list` for names or `prompt-library remove review-diff --yes` to delete an entry. `set` / `get` / `search` are also available. Commit and push the ciphertext to `origin` (`enesbala5/config`) for backup; Git is not required for local publishing. Pulling ciphertext changes on an authorized machine already running the service refreshes its prompts without a switch. Keep the identity recoverable separately. Deleting an entry doesn't erase it from older Git commits.

By default `prompt-library edit` uses `$PROMPT_LIBRARY_EDITOR`, then `$VISUAL`, then `$EDITOR`, then `vi`. For Zed, use `PROMPT_LIBRARY_EDITOR='zeditor --new --wait' prompt-library edit review-diff`. Check your editor's backup, history, and recovery settings first. The first lines of the scratch Markdown optionally define the description (`description: "Short label"` between `---` lines); write the prompt below. Closing without saving or a nonzero editor exit leaves the ciphertext unchanged. Keep bodies portable if sharing them: the harnesses may still interpret their own placeholders. OpenCode also executes its native shell interpolation, so only install prompts you trust.

## Files and activation

| Path | What happens |
| --- | --- |
| `tools/prompts/private/prompts.json.age` | Working encrypted JSON map. The CLI saves it here; the user service decrypts this same file with agenix at startup and after changes. The ciphertext is not imported into the Nix store by the live module. |
| `$XDG_RUNTIME_DIR/prompt-library/current/` | The user service renders private Markdown and publishes both adapters together. Failures leave the last successful generation in place. The private runtime directory is cleared with the user session. |
| `~/.pi/agent/private-prompts/` | Pi settings explicitly load this Home Manager-managed link. Public templates still load from `tools/pi/agent/prompts/`. |
| `$XDG_CONFIG_HOME/opencode/commands/` (normally `~/.config/opencode/commands/`) | Home Manager owns this link to OpenCode's runtime commands. If you already manage this directory, migrate it or disable the OpenCode adapter; Home Manager won't silently overwrite it. |
| `~/.config/prompt-library/config.json` | Written by Home Manager even before `prompts.json.age` exists (age storage dir, identity, runtime, public dir). |

If prompts do not appear after a save, check `systemctl --user status prompt-library` and `journalctl --user -u prompt-library -b`, then reload the harness. The generated Markdown is plaintext in the private runtime directory, not in the package or Nix store. A running harness and your local user can read them, and invoked prompts may appear in session history and reach your model provider. Don't store credentials in prompts.

Upstream package tests: clone or `nix build github:enesbala5/prompt-library#checks.x86_64-linux.package`, or run `node --test` in that repo (age tests need `agenix` and `ssh-keygen`).
