# Per-host values, set in hosts/<host>/variables.nix and read as config.var.* by NixOS and
# home-manager modules alike. Typed, so a misspelled or missing value fails evaluation.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;

  fonts = {
    lilex = {
      package = pkgs.nerd-fonts.lilex;
      name = "Lilex Nerd Font";
    };
    zed-mono = {
      package = pkgs.nerd-fonts.zed-mono;
      name = "ZedMono Nerd Font";
    };
    iosevka = {
      package = pkgs.nerd-fonts.iosevka;
      name = "Iosevka Nerd Font";
    };
    space-mono = {
      package = pkgs.nerd-fonts.space-mono;
      name = "SpaceMono Nerd Font";
    };
  };
in
{
  options.var = {
    hostname = mkOption { type = types.str; };
    username = mkOption { type = types.str; };
    # A file in themes/, without .nix; system/stylix.nix documents the format.
    theme = mkOption {
      type = types.enum config.var.themes;
      default = "black-metal-immortal";
    };
    themes = mkOption {
      type = types.listOf types.str;
      readOnly = true;
      default = map (lib.removeSuffix ".nix") (
        lib.filter (
          file:
          lib.hasSuffix ".nix" file
          && !lib.elem file [
            "wallpapers.nix"
            "pairs.nix"
            "partner.nix"
          ]
        ) (builtins.attrNames (builtins.readDir ./themes))
      );
      description = "Every theme file's name; read, don't set.";
    };
    # A name from the fonts list above; reads back as the stylix font { package, name }.
    font = mkOption {
      type = types.enum (builtins.attrNames fonts);
      default = "zed-mono";
      apply = name: fonts.${name};
    };
    # Window and bar opacity, 0 to 1; the theme's (system/stylix.nix) unless the host sets them.
    # Mango blurs behind windows and layers only while one of these is below 1.
    opacity = mkOption {
      type = types.submodule {
        options = lib.genAttrs [ "focused" "unfocused" "bar" ] (
          name:
          mkOption {
            type = types.numbers.between 0 1;
            default = config.lib.theme.opacity.${name};
          }
        );
      };
      default = { };
    };
    # xkb_rules_options for mango, e.g. "caps:ctrl_modifier".
    remap = mkOption {
      type = types.str;
      default = "";
    };
    suspendOnBatteryOnly = mkOption {
      type = types.bool;
      default = false;
    };
    # A systemd duration: sleep this long after the screens go off, and SUPER+ALT+h turns the screens
    # off instead of sleeping. Unset, idle sleep runs after 15 idle minutes and SUPER+ALT+h sleeps at once.
    sleepAfterScreenOff = mkOption {
      type = types.nullOr types.str;
      default = null;
    };
    # systemctl verb for idle sleep and the sleep keybind; suspend-then-hibernate waits Sleep.HibernateDelaySec before hibernating.
    idleSleep = mkOption {
      type = types.enum [
        "suspend"
        "suspend-then-hibernate"
        "hibernate"
      ];
      default = "suspend";
    };
    # Wallpaper per output: a role from the theme's wallpaper set (main if the theme lacks it) and a
    # swaybg scaling mode. Unlisted outputs show main, filled. Key external monitors by swaybg's
    # "make model serial" (in its log); connector names like DP-4 change between boots on NVIDIA.
    monitors = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            # Only read for the laptop panel, eDP-1 (home/mango/default.nix).
            scale = mkOption {
              type = types.number;
              default = 1;
            };
            wallpaper = mkOption {
              type = types.str;
              default = "main";
            };
            mode = mkOption {
              type = types.enum [
                "stretch"
                "fit"
                "fill"
                "center"
                "tile"
              ];
              default = "fill";
            };
          };
        }
      );
      default = { };
    };
    rebuildCommand = mkOption {
      type = types.str;
      default = "sudo ${
        if pkgs.stdenv.hostPlatform.isDarwin then "darwin-rebuild" else "nixos-rebuild"
      } switch --flake ~/dev/nixus#${config.var.hostname}";
    };
    # LAN addresses; use config.var.homelab.<name> instead of hardcoding them.
    homelab = mkOption {
      type = types.attrsOf (types.either types.str types.port);
      default = import ./homelab.nix;
    };
  };
}
