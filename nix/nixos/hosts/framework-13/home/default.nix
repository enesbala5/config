{
  inputs,
  lib,
  pkgs,
  config,
  data,
  ...
}:
{
  imports = [
    inputs.zen-browser.homeModules.beta
    inputs.hermes-agent.homeManagerModules.default
    ./programs

    ../../../modules/home/programs/opencode
    ../../../modules/home/programs/codex
    ../../../modules/home/programs/antseed
    ../../../modules/home/programs/local-ai
    ../../../modules/home/programs/prompt-library.nix
  ];

  config = {
    modules.home.opencode.enable = true;
    modules.home.promptLibrary = {
      enable = true;
      pi.enable = true;
      opencode.enable = true;
    };
    modules.home.codex.enable = true;
    modules.home.herdr.enable = true;
    modules.home.herdr.gpui = false;
    modules.home.herdr.desktop.enable = true;
    modules.home.herdr.mobile.enable = false;
    modules.home.dsh.enable = true;
    modules.home.vicinae.enable = true;
    modules.home.figmaLinux.enable = true;
    # DaVinci Resolve now lives on home-server (the GPU host).
    modules.home.davinciResolve.enable = false;
    modules.home.quietMd.enable = true;
    modules.home.chatgpt.enable = true;
    modules.home.claudeDesktop = {
      enable = true;
      fhs = true; # MCP servers need npx/uvx/docker available inside Claude Desktop.
    };
    modules.home.grok = {
      enable = true;
      build.cli.enable = true;
      bot.enable = true;
    };
    modules.home.easyeffects.enable = true;

    # Client for the GPU host: upscale-remote copies clips to home-server, runs
    # upscale-video there under gpu-lease, and pulls the results back.
    modules.home.upscaling = {
      enable = true;
      remote.enable = true;
    };

    modules.home.commands = [
      {
        prefix = "${data.configDirectory}/scripts/utilities";
        entries = {
          manage-sunshine = "manage-sunshine.sh";
          reload-hyprlock = "reload-hyprlock.sh";
          clear-monitor-config = "clear-monitor-lua.sh";
          toggle-polarity = "toggle-polarity.sh";
          toggle-dnd = "dnd-toggle.sh";
          render-macbook = {
            script = "render-macbook";
            runtimeInputs = [ pkgs.jq ];
          };
        };
      }
      {
        prefix = "${data.configDirectory}/scripts/power";
        entries = {
          soft-shutdown = "shutdown.sh";
          soft-reboot = "reboot.sh";
        };
      }
      {
        prefix = "${data.configDirectory}/scripts/audio";
        entries = {
          stt = "handy-bt-toggle.sh";
          tts = "hypr-piper-speak.sh";
        };
      }
    ];

    # Antseed buyer proxy
    modules.home.antseed.enable = false;

    # Home-server llama.cpp endpoint. Options are shared with opencode's
    # provider block (see modules/home/programs/opencode/providers.nix).
    modules.home.localAi.enable = true;

    home.sessionVariables = {
      # Disable Pi's startup version check and update notice.
      PI_SKIP_VERSION_CHECK = "1";
      # Show provider/model in the minimal-footer so the active account is visible.
      PI_MINIMAL_FOOTER_SHOW_PROVIDER = "1";
      # Allow all GTK apps to find the xfsettingsd GTK sync module so they
      # don't emit "Failed to load module xfsettingsd-gtk-settings-sync" warnings
      # when xfsettingsd broadcasts the Gtk/Modules XSetting.
      GTK_PATH = "${pkgs.xfce4-settings}/lib/gtk-3.0";
    };

    home.file =
      let
        pbi = pkgs.kdePackages.plasma-browser-integration;
        chromiumHost = "${pbi}/etc/chromium/native-messaging-hosts/org.kde.plasma.browser_integration.json";
        localAi = config.modules.home.localAi;
      in
      {
        ".config/hypr/hyprlock.conf" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/hypr/hyprlock/configuration.conf";
        };

        ".config/hypr/hypridle.conf" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/hypr/hypridle/configuration.conf";
        };

        ".config/hypr/hyprsunset.conf" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/hypr/hyprsunset/configuration.conf";
        };

        ".config/zed" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/zed";
          recursive = true;
        };

        # Pi has no home-manager module, so version its agent config here.
        # settings.json and keybindings.json are symlinked. auth.json,
        # models-store.json (an HTTP cache), sessions/, and Herdr-managed files
        # under extensions/ stay as local runtime state under ~/.pi.
        ".pi/agent/settings.json" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/settings.json";
        };

        # User-level context file: instructions pi applies in every working
        # directory. Keeps ADHD-shaped output on by default by pointing at the
        # i-have-adhd skill. The source is harness-neutral (misc/agents/) and
        # symlinked here; other agents can link the same file.
        ".pi/agent/AGENTS.md" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/misc/agents/AGENTS.md";
        };

        # ctrl+backspace should delete a word, not delete the session
        # (pi's default binding for app.session.deleteNoninvasive).
        ".pi/agent/keybindings.json" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/keybindings.json";
        };

        # Custom pi themes (e.g. circus.json, derived from the stylix base16
        # scheme). Whole directory is symlinked so new themes just drop in;
        # pi hot-reloads the active user theme from here.
        ".pi/agent/themes" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/themes";
          recursive = true;
        };

        # Only the extension itself is symlinked; the extensions/ directory
        # also holds herdr-agent-state.ts, which Herdr writes at runtime and
        # must stay writable.
        ".pi/agent/extensions/attach-pasted-images.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/attach-pasted-images.ts";
        };

        # /rewind: pick a user message to branch the session from, with optional
        # git worktree restore. Single file, so symlink it like the one above.
        ".pi/agent/extensions/rewind.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/rewind.ts";
        };

        # Ctrl+P inserts "/" into the prompt instead of cycling models.
        ".pi/agent/extensions/ctrl-p-slash.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/ctrl-p-slash.ts";
        };

        # Ctrl+Shift+\ toggles the pi-sidebar-tui sidebar. The package hardcodes
        # Ctrl+Shift+T; extension shortcuts cannot be remapped via
        # keybindings.json, so this adds a second binding that re-dispatches
        # the package's own /sidebar-tui command.
        ".pi/agent/extensions/sidebar-toggle.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/sidebar-toggle.ts";
        };

        # Reports the pi session name to Herdr as the pane's agent title, which
        # Herdr's Auto Title plugin names tabs from. A sibling of
        # herdr-agent-state.ts, not a replacement: Herdr rewrites that file on
        # every integration install, so the title hook has to live beside it.
        ".pi/agent/extensions/herdr-pi-title.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/herdr-pi-title.ts";
        };

        # Modes is a directory extension (index.ts + utils.ts), so the whole
        # directory is symlinked recursively. It owns the normal/plan/ask mode
        # system (Shift+Tab) and replaces the standalone plan-mode extension.
        ".pi/agent/extensions/modes" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/modes";
          recursive = true;
        };

        # Replaces pi's skills catalog (name + full description + path per
        # skill) with a names-only list. ~110 skills cost ~17k tokens per
        # request otherwise; the names cost ~1k. Skills still load on demand:
        # the model reads a SKILL.md when the user names one.
        ".pi/agent/extensions/skills-names-only.ts" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/tools/pi/agent/extensions/skills-names-only.ts";
        };

        ".agents/skills" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/misc/skills";
          recursive = true;
        };

        ".cursor/rules" = {
          source = config.lib.file.mkOutOfStoreSymlink "${data.configDirectory}/misc/rules";
          recursive = true;
        };

        # Plasma Browser Integration native host (Helium)
        ".config/net.imput.helium/NativeMessagingHosts/org.kde.plasma.browser_integration.json".source =
          chromiumHost;
      }
      # Generated rather than symlinked: the URL, model id and context window
      # must match opencode's provider block, and both come from
      # modules.home.localAi. pi never writes models.json, so a store file is
      # safe. The built-in llama.cpp provider is not used: it only talks to a
      # llama.cpp *router* (/llama + a model directory), while home-server runs
      # single-model mode and only speaks plain OpenAI-compatible HTTP.
      // lib.optionalAttrs localAi.enable {
        ".pi/agent/models.json".text = builtins.toJSON {
          "$schema" = "https://pi.dev/schemas/models.schema.json";
          providers.home-server = {
            name = "Home Server (llama.cpp)";
            baseUrl = localAi.baseUrl;
            api = "openai-completions";
            # llama-server runs without --api-key and ignores the header; a
            # literal key is what makes the model selectable in /model.
            apiKey = "local";
            authHeader = false;
            models = [
              {
                id = localAi.modelId;
                name = localAi.modelName;
                reasoning = localAi.thinking;
                contextWindow = localAi.contextWindow;
                maxTokens = localAi.maxOutputTokens;
                cost = {
                  input = 0;
                  output = 0;
                  cacheRead = 0;
                  cacheWrite = 0;
                };
                # Only meaningful when localAi.thinking is on: this maps pi's
                # thinking level onto chat_template_kwargs.enable_thinking, and
                # thinking must be off for a 4B model inside a 16K window.
                # Inert for the current 2507 build, which emits no reasoning.
                compat.thinkingFormat = "qwen-chat-template";
              }
            ];
          };
        };
      };

    systemd.user = {
      services = {
        xfsettingsd = {
          Unit = {
            Description = "xfsettingsd";
            After = [ "graphical-session-pre.target" ];
            PartOf = [ "graphical-session.target" ];
          };

          Install.WantedBy = [ "graphical-session.target" ];

          Service = {
            Environment = [
              "PATH=${data.homeDirectory}/bin"
              "GTK_PATH=${pkgs.xfce4-settings}/lib/gtk-3.0"
            ];
            ExecStart = "${pkgs.xfce4-settings}/bin/xfsettingsd";
            Restart = "on-abort";
          };
        };
      };
    };
  };
}
