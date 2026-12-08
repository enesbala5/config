# Plan: Verify, no changes (~2 min).

- Status: complete
- Created: 2026-12-08T23:11:46.863Z
- Project: `/home/e/config`

## Steps

- [x] 1. Verify, no changes (~2 min).
- [x] 2. Pin PQ KEX client-side
- [x] 3. Enforce off-NIST host/user key algorithms
- [x] 4. Same pin server-side
- [x] 5. Explicitly skip
- [x] 6. After rebuild (~3 min).

## Plan

Verified enough to answer directly. Short version: **you're already ~90% there and the remaining part can't be fixed today.**

## What the actual state is

- **KEX / session encryption: already post-quantum.** OpenSSH ≥9.9 defaults to `mlkem768x25519-sha256` (hybrid X25519 + ML-KEM-768). nixpkgs `nixos-26.05` ships OpenSSH 10.x, so both your hosts negotiate PQ by default. Nothing to install.
- **Curves: you're already off NSA curves.** `~/.ssh/id_ed25519` + x25519 KEX = Curve25519 (Bernstein), not NIST P-256/384/521. No backdoor-curve exposure.
- **Keys/signatures: not PQ, and no fix exists.** ed25519 falls to Shor's algorithm, but OpenSSH has no shipped ML-DSA host/user key support (as of 10.x it's a draft only), agenix/age wraps only X25519, and GitHub/GitLab accept no PQ keys. Practical risk is low: a future quantum attacker still needs the *session* key, which is now PQ-protected.

So "minimal work" = pin what you already get, and hard-disable the NIST algorithms so nothing can silently downgrade you.

Plan:

1. **Verify, no changes (~2 min).** Run `ssh -V`, `ssh -Q kex | grep -E 'mlkem|sntrup'`, `ssh -Q key`, `ssh -Q sig`. Gate: if `mlkem768x25519-sha256` is missing, step 2 is "bump openssh" instead of a pin.

2. **Pin PQ KEX client-side** in `settings."*"` of both:
   - `nix/nixos/hosts/framework-13/home/programs/default.nix`
   - `nix/nixos/hosts/home-server/home/programs/default.nix`
   
   Add `KexAlgorithms = "mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org"`. Why: PQ-first ordering, Curve25519 fallback for old servers, zero NIST/DH-group/ECDH-P. Risk: a pre-2016 server that only does `ecdh-nistp*` stops connecting — fix per-host in the agenix `ssh-config` include. `~/.ssh/config` is HM-generated, so do *not* hand-edit it.

3. **Enforce off-NIST host/user key algorithms** in the same two files: `HostKeyAlgorithms` and `PubkeyAcceptedAlgorithms` = `ssh-ed25519` + `rsa-sha2-512`/`rsa-sha2-256` (+ `-cert-v01` variants). Risk: hosts with only an ECDSA host key in `known_hosts` (common on old cloud instances) fail with "no matching host key type" — delete the stale ECDSA line or exempt that host. Phone password login unaffected.

4. **Same pin server-side** in `nix/nixos/modules/base-configuration.nix` → `services.openssh.settings`: `KexAlgorithms` + `HostKeyAlgorithms`. Why: your sshd shouldn't accept NIST either, and with `PasswordAuthentication = true` on framework-13 (forced in `hosts/framework-13/default.nix`), a recorded password login is *exactly* the harvest-now-decrypt-later case PQ KEX now covers. Risk: clients older than OpenSSH 6.5 / PuTTY 0.68 excluded. Keep the curve25519 fallbacks for the phone app.

5. **Explicitly skip** (do not do): new PQ keys (no `ssh-keygen -t` support, agenix can't wrap them, forges reject them); rotating `~/.ssh/id_ed25519` or host keys (no PQ benefit, but re-encrypts every `.age` file via `agenix -r`); Tailscale/WireGuard (no PQ advantage over the above). `ssh-ed25519` agenix recipients stay untouched — no secret re-encryption.

6. **Verify after rebuild (~3 min).** `ssh -vv <host> 2>&1 | grep 'kex: algorithm'` → `mlkem768x25519-sha256`; `ssh -vv github.com 2>&1 | grep 'host key algorithm'` → ed25519. Commit, then rebuild home-server over `scripts/rebuild-switch.sh` (it detaches, since activation bounces sshd).

Files modified: `nix/nixos/hosts/framework-13/home/programs/default.nix`, `nix/nixos/hosts/home-server/home/programs/default.nix`, `nix/nixos/modules/base-configuration.nix`. Total ~25 min plus rebuild.

Want me to execute steps 1–2 first, so you can confirm connections still work before the stricter step 3?
