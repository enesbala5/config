{
  config,
  lib,
  pkgs,
  data,
  hostname,
  ...
}:

let
  # Match the version of the live OpenSEO standalone stack and its restore format.
  version = "v0.1.27";
  upstreamBackup = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/every-app/open-seo/${version}/scripts/celld/backup.mjs";
    hash = "sha256-FgEfmSfaHAzsBEP7XRqZOW3Cd/Nd4tIxWqSk1HerE1Y=";
  };
  run = "${pkgs.bash}/bin/bash ${./backup.sh}";
in
lib.mkIf (config.age.secrets ? openseo-backup-env) {
  systemd.services.openseo-backup = {
    description = "Back up OpenSEO standalone data to Cloudflare R2";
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
      pkgs.nodejs
      pkgs.rclone
      pkgs.restic
    ];
    environment = {
      OPENSEO_PROJECT = "rq7d0gbesp454h1aquvfb6un";
      OPENSEO_COMPOSE = "/data/coolify/services/rq7d0gbesp454h1aquvfb6un/docker-compose.yml";
      OPENSEO_PROXY = "/data/coolify/proxy/caddy/dynamic/openseo.caddy";
      OPENSEO_BACKUP = toString upstreamBackup;
      OPENSEO_VERSION = version;
      OPENSEO_NOTIFY = "${data.configDirectory}/tools/telegram/notify.sh";
      OPENSEO_HOST = hostname;
      RCLONE_CONFIG = config.age.secrets.rclone-conf.path;
    };
    serviceConfig = {
      Type = "oneshot";
      EnvironmentFile = [
        config.age.secrets.default-telegram.path
        config.age.secrets.openseo-backup-env.path
      ];
      StateDirectory = "openseo-backup";
      StateDirectoryMode = "0700";
      UMask = "0077";
      TimeoutStartSec = "2h";
      TimeoutStopSec = "3min";
    };
    script = "${run} backup";
    postStop = "${run} cleanup";
  };

  systemd.timers.openseo-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "04:00";
    };
  };
}
