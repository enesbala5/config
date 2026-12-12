{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  libxcb,
  libxkbcommon,
  libglvnd,
  vulkan-loader,
  wayland,
}:
let
  # wgpu and the Wayland backend dlopen these. They go on RUNPATH, not
  # LD_LIBRARY_PATH: herdr-core copies the app's environment into every
  # terminal it starts.
  dlopenLibs = [
    libglvnd
    vulkan-loader
    wayland
  ];
in
{
  herdr-core = stdenv.mkDerivation (finalAttrs: {
    pname = "herdr-core";
    version = "0.1.23";

    src = fetchurl {
      url = "https://releases.herdr.dev/core/${finalAttrs.version}/herdr-core-linux-x86_64.tar.gz";
      hash = "sha256-wneaGD2NrlGD4Io0krf8sk6V1domOGQoNlqISpwCBm0=";
    };

    dontBuild = true;
    dontConfigure = true;

    # The release tarball has no top-level directory, which stdenv rejects.
    unpackPhase = ''
      runHook preUnpack
      mkdir source
      tar -xzf "$src" -C source
      cd source
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 herdr-core $out/bin/herdr-core
      ln -s herdr-core $out/bin/hc
      install -Dm644 LICENSE THIRD-PARTY-NOTICES -t $out/share/licenses/herdr-core
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      $out/bin/hc --version | grep -Fx "hc ${finalAttrs.version}"
    '';

    meta = {
      description = "Headless terminal runtime for the Herdr desktop app";
      homepage = "https://herdr.dev/core/";
      license = lib.licenses.asl20;
      platforms = [ "x86_64-linux" ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      mainProgram = "hc";
    };
  });

  herdr-app = stdenv.mkDerivation (finalAttrs: {
    pname = "herdr-app";
    version = "0.1.21";

    src = fetchurl {
      url = "https://releases.herdr.dev/app/${finalAttrs.version}/herdr-app-linux-x86_64.tar.gz";
      hash = "sha256-vNUFWyMJJozdnn+ktt36Pjq8XG/7Ez3L5hzqRKSlHTU=";
    };

    nativeBuildInputs = [ autoPatchelfHook ];
    buildInputs = [
      libxcb
      libxkbcommon
      stdenv.cc.cc.lib
    ];

    dontBuild = true;
    dontConfigure = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 herdr-app $out/bin/herdr-app
      install -Dm644 herdr-app.svg $out/share/icons/hicolor/scalable/apps/herdr-app.svg
      install -Dm644 LICENSE THIRD-PARTY-NOTICES -t $out/share/licenses/herdr-app
      runHook postInstall
    '';

    doInstallCheck = true;
    # autoPatchelf runs in postFixup and replaces RUNPATH. A custom
    # installCheckPhase does not run the preInstallCheck hook, so add the
    # dlopen libs here, after fixup.
    installCheckPhase = ''
      patchelf --add-rpath ${lib.makeLibraryPath dlopenLibs} $out/bin/herdr-app
      $out/bin/herdr-app --version | grep -Fx "herdr-app ${finalAttrs.version}"
    '';

    meta = {
      description = "Herdr desktop app";
      homepage = "https://herdr.dev/";
      license = lib.licenses.asl20;
      platforms = [ "x86_64-linux" ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      mainProgram = "herdr-app";
    };
  });
}
