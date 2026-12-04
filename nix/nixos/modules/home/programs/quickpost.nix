{ config, inputs, lib, osConfig, pkgs, ... }:
let
  cfg = config.modules.home.quickpost;
  legacy = "${config.xdg.configHome}/quickpost/karakeep.env";
in
{
  imports = [ inputs.quickpost.homeManagerModules.default ];

  options.modules.home.quickpost = {
    enable = lib.mkEnableOption "the Quickpost composer with the Karakeep publisher";
    karakeepEnvFile = lib.mkOption {
      type = lib.types.str;
      default = osConfig.age.secrets.quickpost-secrets.path;
      defaultText = lib.literalExpression "osConfig.age.secrets.quickpost-secrets.path";
      description = "Private runtime dotenv file; can also point to a user-managed file.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.quickpost = {
      enable = true;
      adapters.karakeep = {
        path = "${config.programs.quickpost.package}/share/quickpost/adapters/karakeep";
        envFile = cfg.karakeepEnvFile;
      };
    };

    # Keep older checkout-based launchers working. Only retire the plaintext
    # after activation can verify a readable, byte-identical replacement.
    home.activation.quickpostMigrateEnv = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      old=${lib.escapeShellArg legacy}
      secret=${lib.escapeShellArg cfg.karakeepEnvFile}
      if [[ "$old" != "$secret" && -f "$old" && ! -L "$old" ]]; then
        if ${pkgs.diffutils}/bin/cmp -s -- "$old" "$secret"; then
          run ${pkgs.coreutils}/bin/ln -sfT -- "$secret" "$old"
        else
          echo "Quickpost: leaving karakeep.env untouched; runtime file unavailable or different." >&2
        fi
      fi
    '';
  };
}
