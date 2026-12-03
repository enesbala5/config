{
  config,
  lib,
  inputs,
  system,
  ...
}:
let
  cfg = config.modules.home.grok.bot;
in
{
  options.modules.home.grok.bot.enable = lib.mkEnableOption "Grok Bot desktop agent";

  config = lib.mkIf cfg.enable {
    home.packages = [ inputs.grok-bot.packages.${system}.default ];
  };
}
