{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.modules.home.ardia;
  ardia = inputs.ardia.packages.${pkgs.stdenv.hostPlatform.system}.ardia;
in
{
  options.modules.home.ardia.enable = lib.mkEnableOption "Ardia web browser";

  config = lib.mkIf cfg.enable {
    # Yucklys wraps chrome directly and skips ardia-launch, which normally
    # forces --ozone-platform=x11. Attached GPUI still needs X11/XWayland
    # until upstream #5077 L5. Hyprland's Xwayland is :0; systemd user env
    # often omits DISPLAY, so default it when unset.
    home.packages = [
      (pkgs.symlinkJoin {
        name = "ardia";
        paths = [ ardia ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/ardia \
            --set-default DISPLAY :0 \
            --add-flags --ozone-platform=x11
        '';
      })
    ];
  };
}
