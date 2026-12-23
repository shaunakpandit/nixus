# LearnHarness' web server, taken from its Linux desktop release: the same Next.js build the Electron app starts,
# run by nixpkgs' Node instead. Building from source needs a dozen npm lockfiles for the same files.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  makeWrapper,
  nodejs,
}:

stdenv.mkDerivation rec {
  pname = "learnharness";
  version = "0.9.3";

  src = fetchurl {
    url = "https://github.com/amosblomqvist/learnharness/releases/download/v${version}/LearnHarness-${version}-amd64.deb";
    hash = "sha256-4UjMvro2rKmvrr6zx10ZrYuD9imu1ZZR1icUlouPh8Q=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
  ];
  # For the prebuilt image, PDF and speech modules.
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib
    cp -r opt/LearnHarness/resources/server/standalone $out/lib/learnharness
    makeWrapper ${lib.getExe nodejs} $out/bin/learnharness --add-flags $out/lib/learnharness/server.js
    runHook postInstall
  '';

  meta = {
    description = "Agent harness for learning (web server only)";
    homepage = "https://github.com/amosblomqvist/learnharness";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "learnharness";
    platforms = [ "x86_64-linux" ];
  };
}
