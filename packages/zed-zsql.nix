# Zed built from the fork github.com/shaunakpandit/zed (branch zsql, with the Database panel):
# the Zed.app its CI publishes for Apple silicon, with self-updating compiled out.
{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "zed-zsql";
  # The fork's release tag is zsql-<version>: the build date and commit.
  version = "20261209-b367e9f";

  src = fetchurl {
    url = "https://github.com/shaunakpandit/zed/releases/download/zsql-${finalAttrs.version}/Zed-aarch64.zip";
    hash = "sha256-QwZGIZyY5KiUgziClqX2pptOg2EyuqWc9wgKnDR5UKc=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "Zed.app";

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications/Zed.app $out/bin
    cp -R . $out/Applications/Zed.app
    ln -s $out/Applications/Zed.app/Contents/MacOS/cli $out/bin/zed
    runHook postInstall
  '';

  # CI signed the app (ad hoc); fixup would strip and patch its binaries and break the signature.
  dontFixup = true;

  meta = {
    description = "Zed with a native SQL client (the zsql fork)";
    homepage = "https://github.com/shaunakpandit/zed";
    license = lib.licenses.gpl3Plus;
    mainProgram = "zed";
    platforms = [ "aarch64-darwin" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
