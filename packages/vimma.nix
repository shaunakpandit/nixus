# Vimma (https://vimma.dev), a keyboard-first Firefox, has no flake or nixpkgs package. This
# repackages its release tarball the way nixpkgs packages firefox-bin and wraps it with
# LibreWolf's own prefs and policies, as nixpkgs does for librewolf-bin.
# Called with `import`, not callPackage, so `.override` stays wrapFirefox's (home-manager
# passes policies through it).
{
  fetchurl,
  firefox-bin-unwrapped,
  lib,
  librewolf-unwrapped,
  runCommand,
  wrapFirefox,
  ...
}@pkgs:
let
  version = "0.1.26";
  src = fetchurl {
    url = "https://github.com/vimma-browser/vimma/releases/download/v${version}/vimma-${version}-linux-x86_64.tar.xz";
    hash = "sha256-Q88WqPmnHpdngn3BBHcy83r7t2jaIDVlKd/0AL9PM08=";
  };
  # Its own derivation: autoPatchelf adds a runpath to every ELF in the browser's output, which
  # makes this static musl binary die with SIGBUS.
  ctl = runCommand "vimma-ctl-${version}" { } ''
    tar xJf ${src} vimma/vimma-ctl
    install -Dm755 vimma/vimma-ctl $out/bin/vimma-ctl
  '';
  unwrapped = firefox-bin-unwrapped.overrideAttrs (old: {
    pname = "vimma-unwrapped";
    inherit version src;
    nativeBuildInputs = old.nativeBuildInputs ++ [
      pkgs.unzip
      pkgs.zip
    ];
    # Backport of upstream 58c361d (#1874): ctrl+j and ctrl+k move in every picker and in live
    # grep, as ctrl+n and ctrl+p do. The patterns exist only before that change, so the first
    # release that has it fails here: drop this then.
    postPatch = ''
      unzip -q browser/omni.ja -d omni
      substituteInPlace omni/chrome/browser/content/browser/vimma/core/{picker,grep}.mjs \
        --replace-fail $'case "ctrl+n":\n      return' $'case "ctrl+n":\n    case "ctrl+j":\n      return' \
        --replace-fail $'case "ctrl+p":\n      return' $'case "ctrl+p":\n    case "ctrl+k":\n      return'
      # Not upstream: the workspace picker opens typing, as tab search does (zap style). Moving
      # a tab from the side panel keeps browse mode, where its Enter becomes m; typing would type it.
      substituteInPlace omni/chrome/browser/content/browser/vimma/ui/picker.mjs \
        --replace-fail 'hint: "j/k move · / search · Enter switch · m move tab here · Esc close",' \
          $'hint: "type to search · ctrl+j/k move · Enter switch · Esc close",\n  typeFirst: true,' \
        --replace-fail '"j/k move · / search · Enter go · Esc keep the new tab"' \
          '"type to search · ctrl+j/k move · Enter go · Esc keep the new tab"' \
        --replace-fail $'this.open();\n    this.row = tab;' \
          $'this.open();\n    this.state = { ...this.state, mode: "browse" };\n    this.render();\n    this.row = tab;'
      rm browser/omni.ja
      (cd omni && zip -qr0X ../browser/omni.ja .)
      rm -r omni
    '';
    installPhase = ''
      mkdir -p $out/lib/vimma $out/bin
      cp -r * $out/lib/vimma
      ln -sf ${ctl}/bin/vimma-ctl $out/lib/vimma/vimma-ctl
      ln -s $out/lib/vimma/vimma $out/bin/vimma
      ln -s ${ctl}/bin/vimma-ctl $out/bin/vimma-ctl
    '';
    passthru = old.passthru // {
      applicationName = "Vimma";
      binaryName = "vimma";
      libName = "vimma";
    };
    meta = old.meta // {
      description = "Keyboard-first web browser built on Firefox";
      homepage = "https://vimma.dev";
      license = lib.licenses.mpl20;
      mainProgram = "vimma";
    };
  });
in
wrapFirefox unwrapped {
  extraPrefsFiles = [
    (import ./autoconfig.nix pkgs {
      name = "librewolf";
      files = librewolf-unwrapped.extraPrefsFiles;
    })
  ];
  inherit (librewolf-unwrapped) extraPoliciesFiles;
}
