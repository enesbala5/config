{
  config,
  data,
  lib,
  ...
}:

let
  cfg = config.modules.home.opencode;

  # Import every sibling module (theme.nix, mcp.nix, providers.nix, …) so a new
  # config area can be added by dropping a .nix file into this directory.
  dir = ./.;

  siblingModules = map (name: dir + "/${name}") (
    builtins.filter (name: name != "default.nix" && builtins.match ".*\\.nix" name != null) (
      builtins.attrNames (builtins.readDir dir)
    )
  );
in
{
  imports = siblingModules;

  options.modules.home.opencode.enable = lib.mkEnableOption "OpenCode";

  config = lib.mkIf cfg.enable {
    programs.opencode.enable = true;

    # OpenCode loads configured instructions in addition to AGENTS.md. Using
    # an absolute path to the neutral rule file avoids managing (or symlinking)
    # ~/.config/opencode/AGENTS.md, which home-manager already owns, and edits
    # here apply without a rebuild.
    programs.opencode.settings.instructions = [ "${data.configDirectory}/misc/agents/AGENTS.md" ];

    # Stylix generates a "stylix" theme and sets tui.theme to it.
    # tui.nix forces "github", so the stylix theme stays available via /theme.
    stylix.targets.opencode.enable = true;
  };
}
