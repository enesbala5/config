{
  config,
  data,
  inputs,
  lib,
  system,
  ...
}:
let
  cfg = config.modules.home.promptLibrary;
in
{
  imports = [ inputs.prompt-library.homeManagerModules.default ];

  options.modules.home.promptLibrary = {
    enable = lib.mkEnableOption "the shared encrypted prompt library";
    pi.enable = lib.mkEnableOption "the Pi prompt-library adapter";
    opencode.enable = lib.mkEnableOption "the OpenCode prompt-library adapter";
  };

  config = lib.mkIf cfg.enable {
    programs."prompt-library" = {
      enable = true;
      userRuntimeDir = "/run/user/${toString data.uid}";
      publicDir = "${data.configDirectory}/tools/pi/agent/prompts";
      storage = {
        type = "age";
        ageMode = "live";
        directory = "${data.configDirectory}/tools/prompts/private";
        agenixPackage = inputs.agenix.packages.${system}.default;
      };
      adapters.pi.enable = cfg.pi.enable;
      adapters.opencode.enable = cfg.opencode.enable;
    };
  };
}
