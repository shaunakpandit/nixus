# Colors, wallpaper, fonts and cursor. The palette and wallpaper come from a file in themes/,
# picked per host with `theme = "<file name>";` (default below). A theme file is a function of
# { wallpapers } (the catalog in themes/wallpapers.nix) returning:
#   scheme     tinted-theming scheme name (github.com/tinted-theming/schemes), or base00..base0F hex
#   polarity   "dark" or "light"
#   wallpaper  wallpapers.<name>, or named roles { main = wallpapers.shiri2; wide = wallpapers.glass; }
#              that hosts assign to outputs with var.monitors
#              (stylix and unassigned outputs use main)
#   colors     optional base16 slot overrides on top of the scheme
#   ghostty    optional Ghostty settings over stylix's, bare hex, e.g. { cursor-color = "F274B1";
#              cursor-text = "000000"; selection-background = "333333"; }; unset keys keep
#              stylix's (cursor-color base05, selection-background base02)
#   ansi       optional terminal palette overrides, ANSI index -> slot, e.g. { "6" = "base0B"; }
#   nvim       optional Neovim colorscheme plugin in place of stylix's base16 one, e.g.
#              { plugin = "black-metal-theme-neovim"; module = "black-metal"; options = { theme = "immortal"; }; }
#              plugin is a pkgs.vimPlugins name; require(module).setup(options) runs, then
#              require(module).load(), or :colorscheme <colorscheme> when that is set
# Modules read the selected theme as config.lib.theme, next to config.lib.stylix.colors.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  themeFiles = lib.mapAttrs' (
    file: _: lib.nameValuePair (lib.removeSuffix ".nix" file) ../themes/${file}
  ) (builtins.removeAttrs (builtins.readDir ../themes) [ "wallpapers.nix" ]);

  file = import themeFiles.${config.theme} {
    wallpapers = import ../themes/wallpapers.nix { inherit (pkgs) fetchurl; };
  };
  theme = {
    colors = { };
    ghostty = { };
    ansi = { };
    nvim = { };
  }
  // file
  // {
    wallpaper = if lib.isDerivation file.wallpaper then { main = file.wallpaper; } else file.wallpaper;
  };

  # deadnix: skip
  lilex = {
    package = pkgs.nerd-fonts.lilex;
    name = "Lilex Nerd Font";
  };
  zed = {
    package = pkgs.nerd-fonts.zed-mono;
    name = "ZedMono Nerd Font";
  };
  # deadnix: skip
  iosevka = {
    package = pkgs.nerd-fonts.iosevka;
    name = "Iosevka Nerd Font";
  };
  # deadnix: skip
  space = {
    package = pkgs.nerd-fonts.space-mono;
    name = "SpaceMono Nerd Font";
  };
in
{
  options.theme = lib.mkOption {
    type = lib.types.enum (builtins.attrNames themeFiles);
    default = "black-metal-immortal";
    description = "A file in themes/, without .nix.";
  };

  config = {
    lib.theme = theme;

    # docs: https://nix-community.github.io/stylix/
    stylix = {
      enable = true;
      # Stylix master lags nixos-unstable's release number after each branch-off; home-manager inherits this.
      enableReleaseChecks = false;
      base16Scheme =
        if builtins.isString theme.scheme then
          "${pkgs.base16-schemes}/share/themes/${theme.scheme}.yaml"
        else
          theme.scheme;
      override = theme.colors;
      # Qt picks icons.dark only when this is "dark".
      inherit (theme) polarity;
      image = theme.wallpaper.main;
      # Dolphin and other Qt/GTK apps have no icons without a theme.
      icons = {
        enable = true;
        package = pkgs.papirus-icon-theme;
        dark = "Papirus-Dark";
        light = "Papirus-Light";
      };
      fonts = {
        serif = zed;

        sansSerif = zed;

        monospace = zed;

        emoji = {
          package = pkgs.noto-fonts-color-emoji;
          name = "Noto Color Emoji";
        };
      };
      cursor = {
        # see: https://github.com/ful1e5/Bibata_Cursor
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
      };

      targets = {
        chromium.enable = true;
      };
    };

    home-manager.sharedModules = [
      {
        lib.theme = theme;
        # rofi is unused, and stylix's rofi target sets the renamed `programs.rofi.font`.
        stylix.targets.rofi.enable = false;
      }
    ];
  };
}
