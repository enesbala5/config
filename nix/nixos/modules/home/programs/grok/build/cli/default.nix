{
  config,
  lib,
  pkgs,
  data,
  ...
}:
let
  cfg = config.modules.home.grok.build.cli;
  grok-build = pkgs.callPackage ./package.nix { };
in
{
  options.modules.home.grok.build.cli.enable =
    lib.mkEnableOption "Grok Build unified CLI (`agent` / `grok` / `cursor-agent`)";

  config = lib.mkIf cfg.enable {
    # Not cursor-nix.cursor-cli — that package is the Cursor channel and would
    # win on PATH after every rebuild.
    home.packages = [ grok-build ];

    # Grok has no home-manager module for its config. Only these files are
    # symlinked; auth, sessions, memory, and debug under ~/.grok stay runtime.
    home.file = {
      ".grok/config.toml" = {
        source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/grok/config.toml";
      };
      ".grok/keybindings.toml" = {
        source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/grok/keybindings.toml";
      };
    };
  };
}
