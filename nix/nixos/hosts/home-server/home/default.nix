{
  inputs,
  pkgs,
  config,
  data,
  ...
}:
{
  imports = [
    ./programs

    ../../../modules/home/programs/opencode
  ];

  # DaVinci Resolve moved here from framework-13 (this is the GPU host).
  modules.home.davinciResolve.enable = true;

  # CLI only — no Grok Bot, no Cursor desktop (IDE stays on framework-13).
  modules.home.grok = {
    enable = true;
    build.cli.enable = true;
  };

  modules.home.commands = [
    {
      prefix = "${data.configDirectory}/scripts/utilities";
      entries.manage-sunshine = "manage-sunshine.sh";
      # npx must resolve: `manage-browser mcp stdio` is the guest/harness MCP command.
      entries.manage-browser = {
        script = "manage-browser.sh";
        runtimeInputs = [ pkgs.nodejs ];
      };
    }
    {
      prefix = "${data.configDirectory}/scripts/hosts/home-server/smartd";
      entries.acknowledge-smartd-error = "acknowledge-error.sh";
    }
  ];

  modules.home.herdr.enable = true;
  modules.home.herdr.core.enable = true;
  modules.home.dsh.enable = false;

  modules.home.upscaling = {
    enable = true;
    video.enable = true;
  };

  # render-worker for delegating Blender composition renders from framework-13.
  modules.home.remoteRender = {
    enable = true;
    server.enable = true;
  };
}
