{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  pkg-config,
  libpulseaudio,
  libxkbcommon,
  pam,
  fontconfig,
  tmux,
  util-linux,
  dejavu_fonts,
  dbus,
  lua5_4,
  nano,
  tzdata,
  coreutils,
  makeFontsConf,
}:

rustPlatform.buildRustPackage {
  pname = "isle";
  version = "0.6.0-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "kebabzter";
    repo = "isle";
    rev = "4aea0dba11d26e0a7ec201c65d757addb755ec66";
    hash = "sha256-TQg6iROUFaM8LE1aQovkggNy87bPOcPXY6eBg59BJ8g=";
  };
  # Our port: runs on mango, sits at the left, always shows CPU, memory and the timer.
  patches = [ ./isle-mango.patch ];

  cargoHash = "sha256-7bZDV5JjWePJAIPW1OO/mx0te6RrbQQp6vxd+uciQIk=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [
    libpulseaudio
    libxkbcommon
    pam
  ];

  nativeCheckInputs = [
    dbus
    fontconfig
    lua5_4
    nano
    tmux
    util-linux
  ];
  FONTCONFIG_FILE = makeFontsConf { fontDirectories = [ dejavu_fonts ]; };
  # What its tests expect of an ordinary system. They keep their files in TMPDIR, outside the home.
  TZDIR = "${tzdata}/share/zoneinfo";
  postPatch = "substituteInPlace src/config.rs --replace-fail /bin/true ${coreutils}/bin/true";
  preCheck = "export HOME=$TMPDIR/home";

  # It asks fc-match for fonts and starts everything through setsid.
  postInstall = ''
    install -Dm644 -t $out/share/man/man1 contrib/isle.1
    install -Dm644 -t $out/share/zsh/site-functions contrib/completions/_isle
    wrapProgram $out/bin/isle --suffix PATH : ${
      lib.makeBinPath [
        fontconfig
        tmux
        util-linux
      ]
    }
  '';

  meta = {
    description = "Dynamic island: bar, launcher, notifications and lock screen in one";
    homepage = "https://github.com/kebabzter/isle";
    license = lib.licenses.mit;
    mainProgram = "isle";
    platforms = lib.platforms.linux;
  };
}
