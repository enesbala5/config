# 📁 config

Self-contained NixOS system and workspace configuration repository.

## Overview

This repository houses the entire declarative environment for my machines. It is designed to be cloned directly to `~/config` and manages everything from core system hardware profiles to user-space tools and encrypted secrets.

## Design & Architecture

- **Declarative & reproducible:** The entire system is fully defined and reproducible across different hardware targets, like my Framework 13.
- **Secret management:** Secure, key-based credential handling integrated natively via Agenix.
- **Custom automation:** Handcrafted operational wrapper scripts to streamline background services like Rclone and Keymapper.
- **Agent modules:** Workflow modules live in `misc/modules/` with thin router skills in `misc/skills/`; see the [sound module](./misc/modules/sound/README.md) for sound-design strategy and audio verification, the [conversion module](./misc/modules/conversion/README.md) for conversion audits, fix plans and verification, and the [video module](./misc/modules/video/README.md) for product video storyboards, reference studies, revisions and read-only reviews.

## Installation

### Preparing Secrets (Agenix)

Agenix decrypts secrets during system activation using the host's SSH key (`/etc/ssh/ssh_host_ed25519_key`). This key must be listed as a recipient in secrets.nix for every secret the host needs.

If setting up a new machine, get its host key (cat /etc/ssh/ssh_host_ed25519_key.pub), add it to secrets.nix (on a machine with host key already configured), and re-encrypt all secrets with `agenix -r` before committing changes & pushing to GitHub. Afterwards, the new machine should be able to decrypt secrets automatically on activation (after pulling changes from the remote).
Alternatively you can skip re-encrypting secrets and use an existing key instead, with the steps listed below:

1. Retrieve key from password manager, eg. "Agenix SSH (System) - Framework 13"
2. Rewrite `/etc/ssh/ssh_host_ed25519_key` with the retrieved key
3. Ensure the key has the correct permissions:

```bash
chmod 600 /etc/ssh/ssh_host_ed25519_key
```

### Fresh Install

```bash
./scripts/rebuild-switch.sh framework-13 --force
```

### Existing Install

```bash
nixos-rebuild-switch framework-13
```

> **Note:** Other useful commands include `nixos-rebuild-switch-logs`, `nixos-rebuild-test`.

### Post-Install

#### Rclone

Agenix secret `rclone-conf` is the source of truth (`/run/agenix/rclone-conf`).

- **CLI / static remotes** (r2, backblaze-b2, …): use `RCLONE_CONFIG=/run/agenix/rclone-conf` (set in session env).
- **Google Drive bisync** (framework-13): activation copies that secret to a writable `~/.config/rclone/rclone.conf` on every rebuild/boot so rclone can refresh OAuth tokens. The systemd unit and `rclone-resync` point at this file.

To verify after install/rebuild:

```bash
cat /run/agenix/rclone-conf
cat ~/.config/rclone/rclone.conf
```

##### Updating the Rclone Configuration

```bash
manage-secret rclone-conf.age
```

Alternatively:

```bash
cd ~/config/nix/secrets && EDITOR='zeditor --wait' agenix -e rclone-conf.age
```

Then rebuild — activation overwrites `~/.config/rclone/rclone.conf` from the updated secret.

## Local app previews over Tailscale

`network-serve` publishes a running local web app as a private HTTPS URL:

```sh
network-serve 3000
network-serve 'http://localhost:5173/settings?tab=profile#details'
network-serve --skill       # Minimal agent instructions
network-serve --help
network-serve --stop 3000   # Local app port, not the public HTTPS port
```

Share the returned address as `Network: https://framework-13.<tailnet>.ts.net/`.
The utility returns the certificate-valid full hostname, reuses an existing private
root mapping, or chooses port 443 followed by 8443–8542 without replacing other
services. Additional apps get separate HTTPS ports rather than fragile URL prefixes.
Paths, queries and fragments are preserved; forwarding always targets the app root.
Only local HTTP(S) upstreams are accepted. The app must already be listening;
`localhost` and `0.0.0.0` normalize to `127.0.0.1`, while `[::1]` remains IPv6.

Both devices need Tailscale and tailnet permission. This does not use Funnel or
expose the app publicly, but other permitted tailnet devices can access it.
The app may need allowed-host/public-origin/HMR settings. A separate API hardcoded
to localhost needs its own reachable URL; this utility does not rewrite app code.

Installed independently of Herdr through Home Manager on `framework-13` after
rebuild/activation. Before activation, use `./scripts/utilities/network-serve`.
Requires Node.js and a logged-in Tailscale daemon with HTTPS enabled and Serve
permission; errors never trigger sudo or a global Serve reset.

Mappings persist until stopped, even when the app exits. `--stop` only removes
unchanged mappings created by this utility, never borrowed existing mappings.
Ownership state lives in `$XDG_STATE_HOME/network-serve` (default
`~/.local/state/network-serve`). Invocations are serialized; after a crash, remove
that directory's `lock` subdirectory only after confirming no invocation is running.
External Serve changes are checked before creation, but avoid changing the same
mapping manually while the command runs.

Tests: `node --test scripts/utilities/tests/network-serve.test.mjs` (fake Tailscale;
no changes to real network configuration).

## Hosts

### Home Server
The home server configuration provisions base system dependencies, firewall rules, and native storage points. Application-level services and environments are layered directly on top using the assets maintained in `./tools`.

#### Infrastructure Run-Steps
- **Coolify / Docker:** Container setups are kept in `./tools/coolify` and updated via the included `upgrade.sh` helper logic.
- **Incus:** Certificate at `./nix/nixos/hosts/home-server/certificates/incus` used to authenticate to Incus Web UI.
- **Production Backups:** Background maintenance workflows execute shell operations using encrypted variables parsed straight out of Agenix (e.g., database states for platforms like Audiobookshelf and custom web apps via restic / rclone).

### Framework 13

#### Sleep and Wake

- **logind** owns lid-close and power-button events: closing the lid or a short power-button press requests suspend; a long press requests power-off. Default dock/external-monitor handling and post-resume holdoff are unchanged.
- **hypridle** owns idle timers and locks the session before suspend. Its wake hook explicitly powers outputs on and verifies DPMS; after suspend it also asks `hyprdynamicmonitors` to recheck the connected outputs once. Idle activity does not reapply the monitor profile.
- **hyprlock** provides the lock screen. There are no compositor lid bindings, acpid power handlers, panel-recovery scripts, or custom resume debounce timers.

After changing the symlinked `hypridle.conf`, log out and back in, or stop the current `hypridle` process and relaunch it with `hyprctl dispatch 'hl.dsp.exec_cmd("hypridle")'` (it is a Hyprland autostart, not a systemd service). Inspect wake attempts with `journalctl -b -t hypr-display-wake`. Test lid wake without input and suspend → unplug Xiaomi → resume → reconnect. After undocking, `hyprctl -j monitors all` should show `eDP-1` powered on, with zero top reservation and the bottom Waybar reservation intact. If DPMS is on but the panel remains dark, investigate the compositor/GPU path rather than adding another suspend handler.

#### Caffeinate

Search **Caffeinate** in Vicinae to toggle two hours of idle inhibition. While active, Waybar shows `CAF 120m` beside the DND indicator (or `CAF ∞` for indefinite mode). Click it to stop; right-click for a duration picker. The indicator disappears when inactive. Vicinae also exposes a **Choose duration** application action.

```bash
caffeinate               # Toggle two hours
caffeinate on 30m        # Replace the current duration
caffeinate on 6h         # Keep awake for six hours (also in the duration picker)
caffeinate on infinity   # Until stopped or the Hyprland session ends
caffeinate menu          # Vicinae duration picker; Escape leaves state unchanged
caffeinate off           # Restore normal idle behavior
```

A transient `caffeinate.service` holds only a systemd **idle** inhibitor. Hypridle stays running: idle dimming, automatic locking, display-off and idle suspend are paused, but manual locking, manual suspend and logind's lid handling remain available. **Automatic locking is paused, so lock manually before leaving the laptop unattended.** Existing brightness/display state is not reset when enabling Caffeinate.

The worker releases its inhibitor on expiry, stop, failure or Hyprland exit; no disabled state survives reboot. It watches the compositor process/socket rather than `graphical-session.target`, which this session does not start. Other applications' inhibitors are not affected. Use `journalctl --user -u caffeinate.service` to investigate startup failures. State is runtime-only under `$XDG_RUNTIME_DIR/caffeinate`; Waybar uses signal 11 and a 15-second fallback refresh.

After adding the module, make sure the new files are tracked by Git before the normal flake rebuild, then rebuild NixOS and restart Waybar. Validate idle suppression, timer expiry, manual locking, and a lid-close/open cycle locally before relying on it. Run the isolated regression tests with `node --test scripts/power/tests/caffeinate.test.mjs`.

#### Ignore Lid

Search **Ignore Lid** in Vicinae to toggle one hour without lid-close suspension. This is independent of Caffeinate. Waybar shows `LID 60m` beside `CAF` while active (or `LID ∞` for indefinite mode), and hides the indicator when inactive. Click to restore normal lid handling; right-click for the duration picker. Vicinae also exposes a **Choose duration** action.

```bash
lid-inhibit               # Toggle one hour of lid inhibition
lid-inhibit on 30m        # Replace the current duration
lid-inhibit on 6h         # Ignore lid events for six hours (also in the duration picker)
lid-inhibit on infinity   # Until stopped or the Hyprland session ends
lid-inhibit menu          # Escape leaves the current state unchanged
lid-inhibit off           # Restore normal lid handling
```

The transient `lid-inhibit.service` holds only a systemd **handle-lid-switch** block inhibitor. It does not block all sleep or change logind configuration. Manual locking, manual suspend, the power button, and Hypridle's idle locking/display-off/suspend timers remain unchanged. **Idle suspend still happens after 30 minutes unless Caffeinate is also enabled.** Enable both toggles to suppress both idle actions and lid-close suspension; Caffeinate also pauses automatic locking.

**Do not put the running laptop in a bag.** Keeping it running with the lid closed can drain the battery or overheat it. Expiry or stopping the inhibitor while the lid is closed may immediately suspend the laptop; open the lid before testing expiry or stop. This toggle does not guarantee that the built-in display stays lit with the lid closed.

Like Caffeinate, Ignore Lid uses a startup-readiness handshake, serialized controls, a suspend-aware timer, and compositor process/socket monitoring. Its inhibitor is released on expiry, stop, failure or Hyprland exit, and does not survive reboot. Runtime state is separate under `$XDG_RUNTIME_DIR/lid-inhibit`; Waybar uses signal 12 with a 15-second fallback refresh. Other applications' inhibitors, including Caffeinate's, are untouched. Failures are reported rather than claiming that lid handling is disabled. Inspect `journalctl --user -u lid-inhibit.service` for startup or authorization errors.

Before a normal flake rebuild, track the new files:

```bash
git add scripts/power/lid-inhibit scripts/power/tests/lid-inhibit.test.mjs \
  nix/nixos/hosts/framework-13/home/programs/lid-inhibit/default.nix
nixos-rebuild-switch framework-13
```

Restart Waybar after rebuilding. With the lid open, enable Ignore Lid and verify `handle-lid-switch` appears in `systemd-inhibit --list`. Test a lid-close/open cycle while active, expiry with the lid open, normal lid-close suspension after disabling, and independence from Caffeinate. Manual suspend should still work. Run isolated power regressions with `node --test scripts/power/tests/*.test.mjs`.

#### Audio Setup

Speaker DSP is the toggleable Home Manager module `modules.home.easyeffects` (Framework 13 enables it). It installs current EasyEffects from nixpkgs-unstable and [cab404/framework-dsp](https://github.com/cab404/framework-dsp) presets patched for EasyEffects 8+ (`kernel-name` instead of the old `kernel-path`).

After a rebuild, `HifiScan+EEGuide` loads on login. EasyEffects waits for the Waybar tray, then keeps its tray icon enabled. Toggle with `modules.home.easyeffects.enable`.


## Secret Management

Secret management is handled by [Agenix](https://github.com/ryantm/agenix). To edit or create secrets you need your **user key** (`~/.ssh/id_ed25519`) listed as a recipient in `secrets.nix` (or manually specify the identity file through `agenix -i`).

> Retrieve your user key from the password manager (e.g. *"Agenix SSH - Framework 13 - e User"*), copy it to `~/.ssh/id_ed25519`, and run `chmod 600 ~/.ssh/id_ed25519`.

To update an existing secret:

```bash
manage-secret <secret-name>
```

Or alternatively:

```bash
cd ~/config/nix/secrets && EDITOR='zeditor --wait' agenix -e # replace zeditor as needed
```

Creating new secrets: add an entry to [`secrets.nix`](./nix/secrets/secrets.nix), then run `manage-secret <secret-name>`.

> Secrets are not accessible in Nix configuration at [nixos](./nix/nixos/) until committed to the repository. Reference them without the `.age` extension - this applies to home-manager configs too.

## Tools

### RClone

Service management commands:

- **`rclone-status`** - View service status (real-time)
- **`rclone-logs`** - Follow service logs
- **`rclone-start`** - Start service (timer, path watcher, service)
- **`rclone-stop`** - Stop service
- **`rclone-resync`** - Full resync (stops service, prompts confirmation, restarts)

### Keymapper

Launch keymapper:

```bash
keymapper -c ~/config/tools/keymapper/configuration.conf
```

## Misc

### Nix Cache

To check if a specific Nix store path is available in a Cachix binary cache, you can use a simple curl command or specialized tools.

1. Check a Specific Path via HTTP
   Every cached path has a corresponding .narinfo file containing its metadata. You can check for its existence by using the store path's hash:

Run curl:

```bash
curl -I https://<your-cache-name>.cachix.org/<hash>.narinfo
```

> Hash can be the commit hash or the store path hash

Success (200 OK): The package is cached.
Failure (404 Not Found): The package is not in the cache.

## Other

Notes available [here](./misc/notes)
