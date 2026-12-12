let
  data = {
    username = "e";
  };

  keys = [
    # Host Keys - Used for authoring secrets
    # ---

    # Framework 13 - /home/e/.ssh/id_ed25519.pub
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGm00Erh3zQ4qlWP9kwXzXvdOovcZ8KmN8Dj/YmYDXVw E - User"

    # Framework 13 - /root/.ssh/id_ed25519.pub
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDLUlxMQpQfFDEH1wc3/B4vGw+HJNyhYQI8xeIBgB86v Framework 13 - Root User"

    # Home Server - /home/e/.ssh/id_ed25519.pub
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL0eRCXdwly0mD+VR5GL6Vr8nvSgdrxZY9xWg4GCnVQj"

    # System Keys - Used while building the system
    # ---

    # Framework 13 - /etc/ssh/ssh_host_ed25519_key.pub
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH7g+sWNdCtaVjPb7nZ8Cp2Hu6b06HgAzWi+k4N9OGrt root@nixos"

    # Home Server - /etc/ssh/ssh_host_ed25519_key.pub
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOVWSIkl769OhawintQNchyZ/5md0qWsqsWP67bO8MIO root@nixos"
  ];

  userConfig = {
    publicKeys = keys;
    owner = data.username;
    mode = "0600";
  };

  rootConfig = {
    publicKeys = keys;
    owner = "root";
  };
in
{
  # Only the Framework user (editing) and host (activation) need this file.
  "quickpost-secrets.age" = userConfig // {
    publicKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGm00Erh3zQ4qlWP9kwXzXvdOovcZ8KmN8Dj/YmYDXVw"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIH7g+sWNdCtaVjPb7nZ8Cp2Hu6b06HgAzWi+k4N9OGrt"
    ];
    hosts = [ "framework-13" ];
  };

  # General
  # -------------------------------
  "e-auth.age" = userConfig;
  "default-telegram.age" = userConfig;
  "rclone-conf.age" = userConfig;

  # OpenCode
  # -------------------------------
  # Provider API keys (Anthropic), merged by opencode via OPENCODE_CONFIG.
  "opencode-secrets.json.age" = userConfig;

  # MCP bearer tokens shared by Cursor, Zed, pi, and OpenCode.
  # JSON: { "TWENTY_MCP_TOKEN", "COOLIFY_HETZNER_TOKEN", "COOLIFY_HOME_TOKEN", "UMAMI_MCP_TOKEN" }
  "mcp-secrets.json.age" = userConfig;

  # Zernio workspace credentials and platform allowlists (not MCP env vars).
  "zernio-secrets.json.age" = userConfig;

  # Codex
  # -------------------------------
  # DeepSeek API key (raw `sk-…`), injected as DEEPSEEK_API_KEY by the codex
  # wrapper. See modules/home/programs/codex/wrapper.nix.
  "deepseek-api-key.age" = userConfig;

  # Coolify
  "coolify-env.age" = rootConfig;
  # Karakeep gateway runtime vars: KARAKEEP_API_ADDR and KARAKEEP_API_KEY.
  "karakeep-mcp-env.age" = rootConfig;

  # Caddy / Let's Encrypt DNS-01
  # Contains: CF_API_TOKEN=<Cloudflare token with Zone:DNS:Edit on enesbala.com>
  "caddy-cloudflare-env.age" = rootConfig;

  # Systemd Services
  # -------------------------------
  "merre-database-backup-env.age" = rootConfig;
  "coverlttr-database-backup-env.age" = rootConfig;
  "audiobookshelf-database-backup-env.age" = rootConfig;
  "karakeep-backup-env.age" = rootConfig;
  "openseo-backup-env.age" = rootConfig // {
    hosts = [ "home-server" ];
  };
  "uptime-kuma-database-backup-env.age" = rootConfig;
  "twenty-crm-backup-env.age" = rootConfig;
  "dbflux-backup-env.age" = rootConfig;
  "activitywatch-backup-env.age" = rootConfig;
  "hermes-agent-backup-env.age" = rootConfig;
  "ai-agent-backup-env.age" = rootConfig;
  "garage-backup-local-env.age" = rootConfig;
  "garage-backup-cloud-env.age" = rootConfig;

  "garage-s3-env.age" = rootConfig;

  "restart-cloudflared-service-env.age" = rootConfig;
  "notify-server-boot-service-env.age" = rootConfig;
  "incus-ai-agent-secrets.age" = rootConfig;
  # After `manage-secret hermes-agent-secrets.age`:
  "hermes-agent-secrets.age" = rootConfig;

  # SSH
  # -------------------------------
  "ssh-config.age" = rootConfig; # Framework 13
  "home-server-ssh-config.age" = rootConfig;

  #  Keys
  "amd-server-private-key.age" = userConfig;
  "brennero-docker-private-key.age" = userConfig;
  "brennero-gitlab-private-key.age" = userConfig;
  "davide-server-private-key.age" = userConfig;
  "github-private-key.age" = userConfig;
  "github-f.age" = userConfig;
  "gitlab-deploy-private-key.age" = userConfig;
  "home-server-private-key.age" = userConfig;
  "laconics-azure-private-key.age" = userConfig;
  "marina-casino-private-key.age" = userConfig;

  # Antidetect browsers (framework-13)
  # -------------------------------
  # Multi-country proxy list and credentials; see the antidetect README for the CSV template.
  # Edit with: manage-secret proxies.age
  "proxies.age" = userConfig;
}
