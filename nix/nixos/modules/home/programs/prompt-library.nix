{
  config,
  data,
  inputs,
  lib,
  pkgs,
  system,
  ...
}:
let
  cfg = config.modules.home.promptLibrary;
  root = "${data.configDirectory}/tools/prompts";
  ciphertext = ../../../../../tools/prompts/private/prompts.json.age;
  hasLibrary = builtins.pathExists ciphertext;
  # Package only source code + ciphertext, never the decrypted runtime files.
  renderer = ../../../../../tools/prompts/library.mjs;
  userRuntime = "/run/user/${toString data.uid}";
  managedPath =
    harness: config.lib.file.mkOutOfStoreSymlink "${userRuntime}/prompt-library/current/${harness}";
  secretPath =
    builtins.replaceStrings [ "\${XDG_RUNTIME_DIR}" ] [ userRuntime ]
      config.age.secrets.prompt-library.path;
  shell = lib.escapeShellArg;
  publicPrompts = "${data.configDirectory}/tools/pi/agent/prompts";
  package = pkgs.writeShellApplication {
    name = "prompt-library";
    runtimeInputs = [
      pkgs.nodejs
      pkgs.util-linux
    ];
    text = ''
      export PROMPT_LIBRARY_REPO=${shell data.configDirectory}
      export PROMPT_LIBRARY_AGENIX=${lib.getExe inputs.agenix.packages.${system}.default}
      umask 077
      case "''${1:-}" in
        edit|remove)
          : "''${XDG_RUNTIME_DIR:?XDG_RUNTIME_DIR is required}"
          exec flock -n -E 75 "$XDG_RUNTIME_DIR/prompt-library-edit.lock" \
            node ${shell "${root}/library.mjs"} "$@"
          ;;
        *) exec node ${shell "${root}/library.mjs"} "$@" ;;
      esac
    '';
  };
  render = pkgs.writeShellScript "render-prompt-library" ''
    exec ${lib.getExe pkgs.nodejs} ${renderer} render ${shell secretPath} \
      "$RUNTIME_DIRECTORY" ${shell publicPrompts}
  '';
in
{
  options.modules.home.promptLibrary = {
    enable = lib.mkEnableOption "the shared encrypted prompt library";
    pi.enable = lib.mkEnableOption "the Pi prompt-library adapter";
    opencode.enable = lib.mkEnableOption "the OpenCode prompt-library adapter";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      { home.packages = [ package ]; }
      (lib.mkIf hasLibrary {
        age.secrets.prompt-library = {
          name = "prompt-library.json";
          file = ciphertext;
          mode = "0400";
        };

        home.file.".pi/agent/private-prompts" = lib.mkIf cfg.pi.enable {
          source = managedPath "pi";
        };
        xdg.configFile."opencode/commands" = lib.mkIf cfg.opencode.enable {
          source = managedPath "opencode";
        };

        systemd.user.services.prompt-library = {
          Unit = {
            Description = "Render encrypted prompt library for coding harnesses";
            Requires = [ "agenix.service" ];
            After = [ "agenix.service" ];
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = render;
            RuntimeDirectory = "prompt-library";
            RuntimeDirectoryMode = "0700";
            # Keep the previous generation if a new activation fails. The
            # user runtime filesystem is still cleared when the session ends.
            RuntimeDirectoryPreserve = "yes";
            UMask = "0077";
            # The runtime agenix path is stable. Change the unit when the input
            # changes so Home Manager restarts it after switching generations.
            Environment = [ "PROMPT_LIBRARY_CIPHERTEXT=${ciphertext}" ];
          };
          Install.WantedBy = [ "default.target" ];
        };
      })
    ]
  );
}
