{
  config,
  lib,
  pkgs,
  data,
  hostname,
  ...
}:

let
  run = "${pkgs.bash}/bin/bash ${./backup.sh}";
in
lib.mkIf (config.age.secrets ? karakeep-backup-env) {
  systemd.services.karakeep-backup = {
    description = "Back up Karakeep data to Cloudflare R2";
    requires = [
      "docker.service"
      "network-online.target"
    ];
    after = [
      "docker.service"
      "network-online.target"
    ];
    path = [
      pkgs.bash
      pkgs.coreutils
      pkgs.curl
      pkgs.docker
      pkgs.rclone
      pkgs.restic
    ];
    environment = {
      KARAKEEP_VOLUME = "isonjl7spme4ijw2aodiidwp_karakeep-data";
      KARAKEEP_NOTIFY = "${data.configDirectory}/tools/telegram/notify.sh";
      KARAKEEP_HOST = hostname;
      RCLONE_CONFIG = config.age.secrets.rclone-conf.path;
    };
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = [
        config.age.secrets.default-telegram.path
        config.age.secrets.karakeep-backup-env.path
      ];
      StateDirectory = "karakeep-backup";
      StateDirectoryMode = "0700";
      UMask = "0077";
      TimeoutStartSec = "2h";
      TimeoutStopSec = "2min";
    };
    script = "${run} backup";
    # Runs on success, error, cancellation, or timeout; retries a pending restart.
    postStop = "${run} cleanup";
  };

  systemd.timers.karakeep-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "03:45";
      Persistent = true;
    };
  };
}
