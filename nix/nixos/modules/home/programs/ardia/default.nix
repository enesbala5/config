{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.modules.home.ardia;
in
{
  imports = [ inputs.ardia.homeManagerModules.default ];

  options.modules.home.ardia.enable = lib.mkEnableOption "Ardia web browser";

  config = lib.mkIf cfg.enable {
    programs.ardia.enable = true;
  };
}
