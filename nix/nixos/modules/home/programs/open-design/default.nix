{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  options.modules.home.openDesign.enable = lib.mkEnableOption "Open Design desktop client";

  config = lib.mkIf config.modules.home.openDesign.enable {
    home.packages = [ inputs.opendesign.packages.${pkgs.stdenv.hostPlatform.system}.open-design ];
  };
}
