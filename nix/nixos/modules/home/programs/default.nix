{
  pkgs,
  unstable,
  data,
  inputs,
  system,
  ...
}:
{
  imports = [
    # shell
    ./zsh
    ./commands

    ./git

    # window manager / desktop stuff
    ./waybar # status bar
    # ./hyprland # window manager
    # ./tofi.nix # app launcher

    ./dunst # notification daemon
    ./kitty # terminal emulator
    ./herdr
    ./dsh
    ./vicinae
    ./figma-linux
    ./penpot-desktop
    ./davinci-resolve
    ./quiet-md
    ./ardia
    ./zed/delta
    ./openscreen
    ./open-design
    ./wlctl
    ./chatgpt
    ./claude-desktop
    ./grok
    ./easyeffects
    ./upscaling
    ./remote-render

    # ./firefox # web browser
    # ./spicetify.nix # spotify retheming
  ];

  home.packages =
    (with pkgs; [
      # System
      # ------------------------------------------------------------------------------------------
      dunst # Notification Daemon
      brillo # Brightness Control

      # Shell
      # ------------------------------------------------------------------------------------------
      zsh
      zsh-powerlevel10k
      fzf
      zoxide
      tree # display contents of a directory as a file tree
      which # find locations of executables
      bat # Text Preview
      fastfetch # Display system info. neofetch was removed in 26.05.

      # Audio
      # ------------------------------------------------------------------------------------------
      playerctl # useful tui for controlling media

      # User Interface
      # ------------------------------------------------------------------------------------------
      hyprcursor # Cursor Manager
      # hyprshade # Display Hue

      # ---
      # Wallpaper
      waypaper
      swaybg
      # Dock for Hyprland

      # Development
      # ------------------------------------------------------------------------------------------
      devenv # Super Easy Development Environments, esp w/ direnv
      gh # Github CLI
      lazydocker # Docker TUI
      cloudflared # Cloudflare Tunnel

      # ---
      # Nix Language
      nixd
      nixfmt

      # ---
      # LaTex
      texlive.combined.scheme-full

      # Tools
      # ------------------------------------------------------------------------------------------

      unzip # Unzip Files
      unrar-free # Extract .rar files
      p7zip # 7zip
      vlc # Media Player
      btop # Process Viewer

      openssl # SSL Certificates

      gparted
      # rquickshare

      file

      # Functionality
      # ------------------------------------------------------------------------------------------
      grim # screenshot utility
      slurp # for selecting parts of the screen

      cliphist # Clipboard History
      xdg-utils # open links in browser
      wl-clipboard # clipboard utilities (wl-copy & wl-paste)
      blueman
      sshpass
      pasystray
      appimage-run

      qbittorrent # qt torrent client
      transmission_4-gtk # gtk torrent client

      pulsemixer # audio control
      pulseaudio # provides pactl (client only, talks to PipeWire pulse socket)

      stremio-linux-shell # Video Streaming. stremio was removed with Qt5 webengine.
    ])
    # Unstable packages
    # ---
    ++ (with unstable; [
      google-chrome # Web Browser
    ])
    # Flakes
    # ---
    ++ (with inputs; [
      hyprdynamicmonitors.packages.${system}.default
      helium-browser.packages.${system}.default
    ]);

  programs = {
    rofi = {
      enable = true;
      package = pkgs.wofi;
      # theme = "${data.configDirectory}/tools/rofi/theme.rasi";
    };

    direnv = {
      enable = true;
      enableZshIntegration = true;
      enableBashIntegration = true; # see note on other shells below
      nix-direnv.enable = true;
    };
  };

  stylix = {
    enable = true;
    polarity = "dark";
    autoEnable = true;

    # gtk.iconTheme.package = pkgs.papirus-icon-theme;
    # gtk.iconTheme.name = "Papirus";

    base16Scheme = data.schemes.dark;

    fonts = {
      serif = {
        package = pkgs.dejavu_fonts;
        name = "DejaVu Serif";
      };

      sansSerif = {
        package = pkgs.geist-font;
        name = "Geist Medium";
      };

      monospace = {
        name = "Fira Code Retina";
        # Match the system package so the variable face does not shadow the static ones.
        package = pkgs.fira-code.override { useVariableFont = false; };
      };
    };

    # cursor = {
    #   # name = "Capitaine Cursors";
    #   name = "Bibata-Modern-Classic";
    #   size = 5;
    #   package = pkgs.bibata-cursors;
    #   # gtk.enable = true;
    #   # x11.enable = true;
    # };

    opacity = {
      desktop = 0.3;
      applications = 0.7;
      terminal = 0.8;
      popups = 0.8;
    };

    targets = {
      waybar.enable = true;
      rofi.enable = false;
      dunst.enable = false;
      zed.enable = true;
      vicinae.enable = true;
      opencode.enable = true; # theme owned by opencode module (see opencode/theme.nix)
    };
  };

  # ------------------------------------------------------------------------------------------
  # Services
  # ------------------------------------------------------------------------------------------

  services = {
    udiskie.enable = true;
  };
}
