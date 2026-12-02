# Karakeep backup (Coolify Home)

`karakeep-backup.timer` runs daily at 03:45 (server time). The job stages the
entire `/data` Docker volume (SQLite, sidecars, and local assets) while the web
container is stopped. It starts the container before uploading to R2. The
snapshot policy is 7 daily, 4 weekly, and 3 monthly, scoped to `karakeep`.

## Enable and verify

1. Add `"karakeep-backup-env.age" = rootConfig;` to `nix/secrets/secrets.nix`
   alongside the other backup secrets, then provision the ciphertext with
   `manage-secret karakeep-backup-env.age`. It needs `RESTIC_REPOSITORY`
   (use `rclone:r2:backups/karakeep`) and `RESTIC_PASSWORD`. The service uses
   the existing `rclone-conf` and `default-telegram` secrets.
2. Deploy the secret registration and ciphertext together, then rebuild
   `home-server`. Until registered, NixOS does not install the service or timer.
   Initialize the dedicated repository once with `r2restic init` below (skip
   `init` if it already exists; use `r2restic cat config` to verify instead).
3. In a maintenance window run `sudo systemctl start karakeep-backup.service`.
   Check `sudo journalctl -u karakeep-backup.service -n 50`, verify the web
   app is back up, and check the timer with `systemctl list-timers karakeep-backup.timer`.

```bash
# Run on home-server after activation.
r2restic() {
  sudo systemd-run --wait --collect --pty \
    -p EnvironmentFile=/run/agenix/karakeep-backup-env \
    -E RCLONE_CONFIG=/run/agenix/rclone-conf \
    -E PATH=/run/current-system/sw/bin \
    /run/current-system/sw/bin/restic "$@"
}
```

## Test a restore

1. List snapshots with `r2restic snapshots --tag karakeep`. Restore the chosen
   ID with `r2restic restore <snapshot-id> --target <private-scratch-dir>`.
2. Find the restored `data` tree and check its SQLite database with
   `PRAGMA integrity_check;`. Populate a **new** volume from that tree,
   preserving ownership, and boot an isolated Karakeep stack at the backed-up
   version. Verify a login, bookmarks, and attachments before using this backup
   for disaster recovery. Never test against the live volume.
3. `/meili_data` is not backed up. Use a fresh Meilisearch index in the test
   stack and reindex from Karakeep's admin settings; verify that search works.
   Keep the Coolify stack definition and its secrets (including the app's
   secret and any external storage configuration) recoverable separately.
