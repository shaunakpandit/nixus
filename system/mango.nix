{ pkgs, inputs, ... }:
{
  imports = [ inputs.mangowm.nixosModules.mango ];

  programs.mango = {
    enable = true;
    # DisplayPort monitors drop off the bus on suspend, and mango then showed every hidden scratchpad.
    package = inputs.mangowm.packages.${pkgs.stdenv.hostPlatform.system}.mango.overrideAttrs (old: {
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
