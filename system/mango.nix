{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;

  # 1.33.0 aborts the compositor when a palm on the touchpad lifts to a hover; 1.33.1 has this fix.
  libinput = pkgs.libinput.overrideAttrs (old: {
    patches =
      (old.patches or [ ])
      ++ lib.optional (old.version == "1.33.0") ../packages/libinput-former-palm-hover.patch;
  });
  wlroots_0_20 = pkgs.wlroots_0_20.override { inherit libinput; };

  dependencies =
    name: package:
    lib.filter (dependency: dependency.pname or null == name) (
      package.buildInputs ++ package.propagatedBuildInputs
    );
  # mango links libinput itself, through wlroots, and through scenefx's wlroots.
  linkedLibinputs =
    mango:
    lib.concatMap (dependencies "libinput") (
      [ mango ] ++ lib.concatMap (dependencies "wlroots") ([ mango ] ++ dependencies "scenefx" mango)
    );
in
{
  imports = [ inputs.mangowm.nixosModules.mango ];

  assertions = [
    {
      assertion = lib.all (linked: linked.drvPath == libinput.drvPath) (
        linkedLibinputs config.programs.mango.package
      );
      message = "system/mango.nix: mango links a libinput other than this host's. mangowm's flake builds against plain nixpkgs, which skips Aurora's trackpad patches and the fix for the 1.33.0 touchpad crash; override libinput, wlroots_0_20 and scenefx in programs.mango.package.";
    }
  ];

  programs.mango = {
    enable = true;
    # DisplayPort monitors drop off the bus on suspend, and mango then showed every hidden scratchpad.
    package =
      (inputs.mangowm.packages.${system}.mango.override {
        inherit libinput wlroots_0_20;
        scenefx = inputs.mangowm.inputs.scenefx.packages.${system}.default.overrideAttrs (old: {
          buildInputs = map (
            input: if input.pname or null == "wlroots" then wlroots_0_20 else input
          ) old.buildInputs;
        });
      }).overrideAttrs
        (old: {
          patches = (old.patches or [ ]) ++ [ ../packages/mango-keep-scratchpads-hidden.patch ];
        });
  };

  # Caffeine (home/mangobar.nix) and home/joystickIdleInhibit.nix hold idle off with wlinhibit;
  # upstream spins forever once mango goes away and can hang on SIGTERM. checks.wlinhibit-exits.
  nixpkgs.overlays = [
    (_final: prev: {
      wlinhibit = prev.wlinhibit.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../packages/wlinhibit-exit-on-disconnect.patch ];
      });
    })
  ];

  xdg.terminal-exec = {
    enable = true;
    settings = {
      default = [
        "ghostty.desktop"
      ];
    };
  };

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    cliphist
    wl-clipboard
    grim
    slurp
    swaybg

    wlr-randr

    brightnessctl
    wireplumber
    playerctl
  ];
}
