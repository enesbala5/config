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
  ciphertext = ../../../../../tools/prompts/private/prompts.json.age;
  hasLibrary = builtins.pathExists ciphertext;
  userRuntime = "/run/user/${toString data.uid}";
  privateDir = "${data.configDirectory}/tools/prompts/private";
  publicDir = "${data.configDirectory}/tools/pi/agent/prompts";
  package = inputs.prompt-library.packages.${system}.default;
  agenixPackage = inputs.agenix.packages.${system}.default;
  # Pre-ciphertext CLI: same age dir the HM module will own after the first rebuild.
  bootstrap = pkgs.writeShellApplication {
    name = "prompt-library";
    text = ''
      export PROMPT_LIBRARY_AGENIX=${lib.escapeShellArg (lib.getExe agenixPackage)}
      exec ${lib.escapeShellArg (lib.getExe package)} \
        --storage age \
        --dir ${lib.escapeShellArg privateDir} \
        --identity ${lib.escapeShellArg "${config.home.homeDirectory}/.ssh/id_ed25519"} \
        --public-dir ${lib.escapeShellArg publicDir} \
        --runtime ${lib.escapeShellArg "${userRuntime}/prompt-library"} \
        "$@"
    '';
  };
in
{
  imports = [ inputs.prompt-library.homeManagerModules.default ];

  options.modules.home.promptLibrary = {
    enable = lib.mkEnableOption "the shared encrypted prompt library";
    pi.enable = lib.mkEnableOption "the Pi prompt-library adapter";
    opencode.enable = lib.mkEnableOption "the OpenCode prompt-library adapter";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (!hasLibrary) {
        home.packages = [ bootstrap ];
      })

      (lib.mkIf hasLibrary {
        age.secrets.prompt-library = {
          name = "prompt-library.json";
          file = ciphertext;
          mode = "0400";
        };

        programs."prompt-library" = {
          enable = true;
          inherit package;
          userRuntimeDir = userRuntime;
          inherit publicDir;
          storage = {
            type = "age";
            file = ciphertext;
            directory = privateDir;
            identity = "${config.home.homeDirectory}/.ssh/id_ed25519";
            inherit agenixPackage;
          };
          adapters.pi.enable = cfg.pi.enable;
          adapters.opencode.enable = cfg.opencode.enable;
        };
      })
    ]
  );
}
