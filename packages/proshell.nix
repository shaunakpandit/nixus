{
  lib,
  rustPlatform,
  fetchFromGitHub,
  makeWrapper,
  pkg-config,
  aws-lc,
  libpulseaudio,
  libxkbcommon,
  wayland,
  libGL,
  dbus,
  cliphist,
  hyprpicker,
  iputils,
  mpv,
  mpvScripts,
  networkmanager,
  pipewire,
  pulseaudio,
  slurp,
  wf-recorder,
  wl-clipboard,
}:

rustPlatform.buildRustPackage {
  pname = "proshell";
  version = "0.1.0-unstable-2027-01-02";

  src = fetchFromGitHub {
    owner = "shaunakpandit";
    repo = "proshell";
    rev = "84c86b517eedf99596ecb3480eddb7616a51f743";
    hash = "sha256:0c481chdgf4rjbgy6r2g0dp90xp6rrqmmmp3h4c4yfv65q2rnfc5";
  };

  cargoHash = "sha256-FPGlcZgkELe71zCziKAB4TlYpTg0C2nWzsEJTz9/rTU=";

  nativeBuildInputs = [
    makeWrapper
    pkg-config
  ];
  buildInputs = [
    aws-lc
    libpulseaudio
    libxkbcommon
    wayland
  ];
  nativeCheckInputs = [ dbus ];

  # EGL and libwayland-egl are loaded at run time.
  postInstall = ''
    wrapProgram $out/bin/proshell \
      --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath [
          libGL
          wayland
        ]
      } \
      --suffix PATH : ${
        lib.makeBinPath [
          cliphist
          hyprpicker
          iputils
          (mpv.override { scripts = [ mpvScripts.mpris ]; })
          networkmanager
          pipewire
          pulseaudio
          slurp
          wf-recorder
          wl-clipboard
        ]
      }
  '';

  meta = {
    description = "Keyboard-driven control box: launcher, mixer, inbox, music, system tiles, pomodoro and equalizer";
    homepage = "https://github.com/shaunakpandit/proshell";
    license = lib.licenses.mit;
    mainProgram = "proshell";
    platforms = lib.platforms.linux;
  };
}
