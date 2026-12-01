{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  options.modules.home.wlctl.enable = lib.mkEnableOption "wlctl, a NetworkManager terminal UI";

  config = lib.mkIf config.modules.home.wlctl.enable {
    home.packages = [ inputs.wlctl.packages.${pkgs.stdenv.hostPlatform.system}.wlctl ];
  };
}
