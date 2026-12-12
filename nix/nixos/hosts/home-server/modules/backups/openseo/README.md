# OpenSEO backup (Coolify Home)

Runs daily at 04:00 server time. The timer does not catch up after missed runs,
so a reboot won't trigger unexpected daytime downtime. The job uses the
[upstream v0.1.27 backup script](https://github.com/every-app/open-seo/blob/v0.1.27/docs/SELF_HOSTING_DOCKER.md#backup-and-restore)
against the Coolify Compose project. It stops the stack briefly, archives
RustFS data and OpenSEO configuration, and restarts before uploading to R2.
The runtime cache and generated web config are not needed for restore.

The encrypted restic snapshot includes the upstream bundle and the Coolify
Compose file, environment, and custom Caddy config. Retention is 7 daily,
4 weekly and 3 monthly snapshots tagged `openseo`. Failures notify Telegram.
Keep the repository password and R2 access recoverable independently.
Review the script pin and restore procedure when upgrading OpenSEO.

## Enable and verify

1. Provision `openseo-backup-env.age` via `manage-secret` with
   `RESTIC_REPOSITORY=rclone:r2:backups/openseo` and `RESTIC_PASSWORD`.
   The secret is already registered for `home-server`; the module remains
   inactive until the ciphertext exists. Add the ciphertext to the flake
   checkout and rebuild `home-server`.
2. Initialize the dedicated repository once with `r2restic init` below.
   If it already exists, use `r2restic cat config` instead.
3. In a maintenance window run `sudo systemctl start openseo-backup.service`.
   Check `sudo journalctl -u openseo-backup.service -n 50`, verify OpenSEO
   is healthy again, and check `systemctl list-timers openseo-backup.timer`.

```bash
# On home-server after activation.
r2restic() {
  sudo systemd-run --wait --collect --pty \
    -p EnvironmentFile=/run/agenix/openseo-backup-env \
    -E RCLONE_CONFIG=/run/agenix/rclone-conf \
    -E PATH=/run/current-system/sw/bin \
    /run/current-system/sw/bin/restic "$@"
}
```

## Test a restore

1. List snapshots with `r2restic snapshots --tag openseo`, and restore a
   snapshot with `r2restic restore <snapshot-id> --target <private-scratch-dir>`.
2. Use the upstream v0.1.27 standalone Compose as the basis for a **new**
   isolated project, with a different project name and unused loopback port.
   Do not run the backed-up Coolify Compose file unchanged: its names and
   routing target production. Use matching storage credentials and the test
   URL for `BETTER_AUTH_URL`. Don't expose the recovered app publicly or let it
   run production schedules or call paid providers during testing.
3. Use the upstream `backup.mjs restore <path-to-restored-bundle>` command
   with the test stack's `COMPOSE_FILE` and `COMPOSE_PROJECT_NAME`. It checks
   the manifest and refuses non-empty volumes. Start the isolated stack and
   verify health, login, and existing project data before trusting the backup.
4. If backup recovery fails, check the journal and recorded container IDs in
   `/var/lib/openseo-backup/restart-containers`. Check the live Coolify stack
   before restarting it manually; only remove the marker after confirming
   recovery.
