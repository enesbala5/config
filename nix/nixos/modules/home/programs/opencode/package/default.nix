{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  libxcb,
  ripgrep,
  wayland,
}:

# Pin the v2 CLI separately so OpenCode updates don't move the shared nixpkgs pin.
stdenv.mkDerivation (finalAttrs: {
  pname = "opencode";
  version = "2.4.6";

  src = fetchurl {
    # The GitHub v2.4.6 tarball reports 1.4.4; use the official v2 npm binary.
    url = "https://registry.npmjs.org/@opencode/cli-linux-x64/-/cli-linux-x64-${finalAttrs.version}.tgz";
    hash = "sha256-fqG7Mk8rmVOu8MR3/TTDIFn3PC6S7srAifkkNpFXTJU=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/opencode "$out/bin/opencode"
    wrapProgram "$out/bin/opencode" \
      --set OPENCODE_DISABLE_AUTOUPDATE true \
      --suffix PATH : ${lib.makeBinPath [ ripgrep ]} \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          stdenv.cc.cc.lib
          wayland
          libxcb
        ]
      }
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    export HOME="$(mktemp -d)"
    "$out/bin/opencode" --version | grep -Fx "opencode v${finalAttrs.version}"
  '';

  meta = {
    description = "OpenCode AI coding agent (official release binary)";
    homepage = "https://opencode.ai/";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "opencode";
    platforms = [ "x86_64-linux" ];
  };
})
