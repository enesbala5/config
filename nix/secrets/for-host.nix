{ lib, hostname }:
let
  registered = import ./secrets.nix;
  # Allow first-time setup before optional ciphertext files exist.
  optional = [
    "zernio-secrets.json.age"
    "karakeep-mcp-env.age"
    "openseo-backup-env.age"
  ];
in
lib.filterAttrs (
  name: secret:
  (!(secret ? hosts) || builtins.elem hostname secret.hosts)
  && (!(builtins.elem name optional) || builtins.pathExists ./${name})
) registered
