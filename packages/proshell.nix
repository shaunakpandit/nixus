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
    rev = "a17942712079533d06d6e8f8014eda1ab8b90776";
    hash = "sha256:0zqbmxs2i9g5l8hd4g3809bkw4vnbxmlxlpf7vrq1812jyvq3hny";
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
