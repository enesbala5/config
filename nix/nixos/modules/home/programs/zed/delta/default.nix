{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  options.modules.home.zed.delta.enable = lib.mkEnableOption "Zed's Delta coding assistant";

  config = lib.mkIf config.modules.home.zed.delta.enable {
    home.packages = [ inputs.delta-nix.packages.${pkgs.stdenv.hostPlatform.system}.delta ];
  };
}
