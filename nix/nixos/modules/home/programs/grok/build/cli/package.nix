{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
}:

# Unified Grok Build CLI (agent-host). Same feed as:
#   curl -fsSL https://x.ai/cli/unified/install.sh | bash
# Pin + hash here; bump version when you want an upgrade (not ~/.grok self-update).
let
  version = "2.0.15";
  platform = "linux-x86_64";
  pname = "grok-build";
  object = "agent-host-${version}-${platform}";
in
stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    url = "https://storage.googleapis.com/grok-build-public-artifacts/cli/unified/${object}";
    hash = "sha256-IP/gzmdkLY4kCS7A5j164MMQjIqvgE+SkGamP1g8988=";
  };

  dontUnpack = true;
  dontStrip = true;
  # Static-pie; fixup would break it.
  dontPatchELF = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/libexec/${pname}/agent-host

    # Disable the upstream auto-updater; upgrades come from this pin.
    makeWrapper $out/libexec/${pname}/agent-host $out/libexec/${pname}/launcher \
      --set GROK_DISABLE_AUTOUPDATER 1

    install -d $out/bin
    for name in agent grok cursor-agent agent-host; do
      makeWrapper $out/libexec/${pname}/agent-host $out/bin/$name \
        --argv0 "$name" \
        --set GROK_DISABLE_AUTOUPDATER 1
    done

    runHook postInstall
  '';

  meta = with lib; {
    description = "Grok Build unified CLI (agent-host)";
    homepage = "https://x.ai/cli";
    license = licenses.unfree;
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    mainProgram = "grok";
    platforms = [ "x86_64-linux" ];
  };
}
