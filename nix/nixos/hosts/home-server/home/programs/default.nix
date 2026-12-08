{
  pkgs,
  config,
  unstable,
  data,
  ...
}:
{
  home.packages =
    (with pkgs; [
      # System
      # ------------------------------------------------------------------------------------------
      dunst # Notification Interface
      networkmanagerapplet # Network Manager Applet

      # Development
      # ------------------------------------------------------------------------------------------
      neovim # Neovim
      vim # Vim

      # Tools
      # ------------------------------------------------------------------------------------------
      nomacs # Image Viewer

      # Functionality
      # ------------------------------------------------------------------------------------------

    ])
    # Unstable packages
    # ---
    ++ (with unstable; [
    ]);
  # Grok Build CLI (`agent` / `cursor-agent`) comes from modules.home.grok.build.cli —
  # do not install cursor-nix.cursor-cli (Cursor-channel agent) or Cursor desktop here.

  programs = {
    ssh = {
      enable = true;
      enableDefaultConfig = false;

      settings."*" = {
        # Post-quantum first, Curve25519 fallback. No NIST ECDH, no finite-field DH.
        KexAlgorithms = "mlkem768x25519-sha256,sntrup761x25519-sha512,sntrup761x25519-sha512@openssh.com,curve25519-sha256,curve25519-sha256@libssh.org";
        # Off the NIST curves: ML-DSA hybrid + Ed25519 + RSA-SHA2 only.
        HostKeyAlgorithms = "ssh-mldsa44-ed25519,ssh-ed25519,rsa-sha2-512,rsa-sha2-256,ssh-mldsa44-ed25519-cert,ssh-ed25519-cert-v01@openssh.com,rsa-sha2-512-cert-v01@openssh.com,rsa-sha2-256-cert-v01@openssh.com";
        PubkeyAcceptedAlgorithms = "ssh-mldsa44-ed25519,ssh-ed25519,rsa-sha2-512,rsa-sha2-256,ssh-mldsa44-ed25519-cert,ssh-ed25519-cert-v01@openssh.com,rsa-sha2-512-cert-v01@openssh.com,rsa-sha2-256-cert-v01@openssh.com";
        ForwardAgent = false;
        AddKeysToAgent = "yes";
        Compression = false;
        ServerAliveInterval = 0;
        ServerAliveCountMax = 3;
        HashKnownHosts = false;
        UserKnownHostsFile = "~/.ssh/known_hosts";
        ControlMaster = "no";
        ControlPath = "~/.ssh/master-%r@%n:%p";
        ControlPersist = "no";
      };

      includes = [ config.age.secrets.home-server-ssh-config.path ];
    };
  };

  services = { };
}
