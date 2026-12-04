# Playwright on NixOS. The shared automation browser is browser-cdp.service;
# `manage-browser` starts it and attaches (it never launches a second browser).
# Harnesses use `manage-browser mcp stdio` as their MCP command.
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
in
{
  home.packages = [
    pkgs.nodejs
    pkgs.curl
  ];

  home.sessionVariables = {
    # No local Chromium bundle on purpose: an accidental chromium.launch() or a
    # headed `playwright test` fails fast instead of opening a stray window.
    # Drive the shared browser over CDP (manage-browser, Playwright MCP). For
    # isolated Playwright Test, pass this as launchOptions.executablePath.
    PLAYWRIGHT_BROWSERS_PATH = "${data.homeDirectory}/.cache/playwright-no-local-browsers";
    PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "1";
    PLAYWRIGHT_MCP_EXECUTABLE_PATH = lib.getExe helium;
  };
}
