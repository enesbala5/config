{ config, lib, ... }:
let
  cfg = config.modules.home.grok.build.desktop;
in
{
  options.modules.home.grok.build.desktop.enable =
    lib.mkEnableOption "Grok Build desktop app (not packaged yet)";

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = false;
        message = "modules.home.grok.build.desktop: no Linux desktop package yet; use build.cli or grok.bot";
      }
    ];
  };
}
