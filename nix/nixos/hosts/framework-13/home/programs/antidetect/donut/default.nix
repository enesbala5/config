# Donut Browser via the upstream flake's release-start app.
# Profiles, cookies, and proxy assignment stay inside Donut.
{
  pkgs,
  lib,
  inputs,
  system,
  config,
  data,
  ...
}:
let
  # The upstream flake exposes only an app, not a package. Wrap the launcher
  # so it lands on PATH and can be used from desktop entries.
  donut = pkgs.writeShellScriptBin "donut" ''
    exec ${inputs.donutbrowser.apps.${system}.release-start.program} "$@"
  '';
  importProxies = pkgs.writeShellScriptBin "donut-import-proxies" ''
    export PROXIES="''${PROXIES:-${config.age.secrets.proxies.path}}"
    exec ${lib.getExe pkgs.python3} ${./import-proxies.py} "$@"
  '';
in
{
  home.packages = [
    donut
    importProxies
  ];

  xdg.desktopEntries.donut = {
    name = "Donut Browser";
    genericName = "Anti-Detect Browser";
    comment = "Open-source anti-detect browser with unlimited profiles";
    icon = "${data.configDirectory}/tools/icons/donut.png";
    exec = "${lib.getExe donut} %U";
    type = "Application";
    terminal = false;
    categories = [
      "Network"
      "WebBrowser"
    ];
    mimeType = [
      "text/html"
      "application/xhtml+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ];
  };
}
