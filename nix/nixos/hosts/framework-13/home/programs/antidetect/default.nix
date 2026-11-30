# Shared antidetect browsers for framework-13 only.
# Browsers manage their own profiles; Nix owns secrets, install, and desktop entries.
{ config, ... }:
{
  imports = [
    ./donut
    ./aliasmode.nix
  ];

  # Make the decrypted proxy list available at runtime (not in the store).
  home.sessionVariables.PROXIES = config.age.secrets.proxies.path;

  # Optional independent toggles (enabled by default so both can be compared).
  # programs.donut.enable = true;
  # programs.aliasmode.enable = true;
}
