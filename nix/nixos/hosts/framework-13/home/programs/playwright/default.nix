# Playwright on NixOS. The shared automation browser is browser-cdp.service.
# Start it with manage-browser. The desk browser is unchanged.
{
  pkgs,
  lib,
  inputs,
  system,
  data,
  ...
}:
let
  helium = inputs.helium-browser.packages.${system}.default;
  cdpEndpoint = "http://127.0.0.1:9333";
in
{
  home.packages = [
    pkgs.nodejs
    pkgs.playwright-driver.browsers
    pkgs.curl
    (pkgs.writeShellScriptBin "helium-cdp" ''
      export HELIUM_BIN="${lib.getExe helium}"
      exec ${data.configDirectory}/scripts/browser/helium-cdp.sh "$@"
    '')
    (pkgs.writeShellScriptBin "playwright-helium" ''
      export HELIUM_BIN="${lib.getExe helium}"
      exec ${data.configDirectory}/scripts/browser/playwright-helium.sh "$@"
    '')
    (pkgs.writeShellScriptBin "playwright-mcp" ''
      exec ${data.configDirectory}/scripts/browser/playwright-mcp.sh "$@"
    '')
  ];

  home.sessionVariables = {
    PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers}";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "1";
    PLAYWRIGHT_MCP_CDP_ENDPOINT = cdpEndpoint;
    PLAYWRIGHT_AGENT_CDP_PORT = "9333";
    PLAYWRIGHT_MCP_EXECUTABLE_PATH = lib.getExe helium;
  };
}
