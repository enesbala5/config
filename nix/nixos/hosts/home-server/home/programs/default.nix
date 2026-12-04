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
