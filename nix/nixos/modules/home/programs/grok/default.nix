{ config, lib, ... }:
{
  imports = [
    ./build
    ./bot
  ];

  options.modules.home.grok.enable = lib.mkEnableOption "Grok (Build CLI + Bot)";

  config.assertions = [
    {
      assertion = !config.modules.home.grok.build.cli.enable || config.modules.home.grok.enable;
      message = "modules.home.grok.build.cli.enable requires modules.home.grok.enable";
    }
    {
      assertion = !config.modules.home.grok.build.desktop.enable || config.modules.home.grok.enable;
      message = "modules.home.grok.build.desktop.enable requires modules.home.grok.enable";
    }
    {
      assertion = !config.modules.home.grok.bot.enable || config.modules.home.grok.enable;
      message = "modules.home.grok.bot.enable requires modules.home.grok.enable";
    }
  ];
}
