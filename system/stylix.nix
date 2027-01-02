# Colors, wallpaper, fonts and cursor. The palette and wallpaper come from a file in themes/,
# picked per host with `var.theme = "<file name>";`, and the font with `var.font` (both in var.nix).
# A theme file is a function of { wallpapers } (the catalog in themes/wallpapers.nix) returning:
#   scheme     tinted-theming scheme name (github.com/tinted-theming/schemes), or base00..base0F hex
#   polarity   "dark" or "light"
#   wallpaper  wallpapers.<name>, or named roles { main = wallpapers.shiri2; vertical = wallpapers.shiri; }
#              that hosts assign to outputs with var.monitors
#              (stylix and unassigned outputs use main)
#   colors     optional base16 slot overrides on top of the scheme
#   opacity    optional { focused, unfocused, bar }, 0 to 1, defaulting to 0.85, 0.8 and 1;
#              a host's var.opacity overrides it
#   ghostty    optional Ghostty settings over stylix's, bare hex, e.g. { cursor-color = "F274B1";
#              cursor-text = "000000"; selection-background = "333333"; }; unset keys keep
#              stylix's (cursor-color base05, selection-background base02)
#   ansi       optional terminal palette overrides, ANSI index -> slot, e.g. { "6" = "base0B"; }
#   nvim       optional Neovim colorscheme plugin in place of stylix's base16 one, e.g.
#              { plugin = "black-metal-theme-neovim"; module = "black-metal"; options = { theme = "immortal"; }; }
#              plugin is a pkgs.vimPlugins name; require(module).setup(options) runs, then
#              require(module).load(), or :colorscheme <colorscheme> when that is set
# Modules read the selected theme as config.lib.theme, next to config.lib.stylix.colors, and
# every theme, with its base16 colors as `palette`, as config.lib.themes.<name> (NixOS only).
# Every theme has a dark/light partner in themes/pairs.nix, for the bar's toggle (home/themeToggle.nix).
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  wallpapers = import ../themes/wallpapers.nix { inherit (pkgs) fetchurl; };
  load =
    name:
    let
      file = import ../themes/${name}.nix { inherit wallpapers; };
    in
    {
      colors = { };
      ghostty = { };
      ansi = { };
      nvim = { };
    }
    // file
    // {
      scheme =
        if builtins.isString file.scheme then
          "${pkgs.base16-schemes}/share/themes/${file.scheme}.yaml"
        else
          file.scheme;
      wallpaper = if lib.isDerivation file.wallpaper then { main = file.wallpaper; } else file.wallpaper;
      opacity = {
        focused = 0.85;
        unfocused = 0.8;
        bar = 1;
      }
      // file.opacity or { };
    };
  theme = load config.var.theme;
in
{
  # claudebox imports this file without a base profile.
  imports = [ ../var.nix ];

  config = {
    lib.theme = theme;
    lib.themes = lib.genAttrs config.var.themes (
      name:
      let
        other = load name;
      in
      other // { palette = (config.stylix.base16.mkSchemeAttrs other.scheme).override other.colors; }
    );

    # docs: https://nix-community.github.io/stylix/
    stylix = {
      enable = true;
      # Stylix master lags nixos-unstable's release number after each branch-off; home-manager inherits this.
      enableReleaseChecks = false;
      base16Scheme = theme.scheme;
      override = theme.colors;
      # Qt picks icons.dark only when this is "dark".
      inherit (theme) polarity;
      image = theme.wallpaper.main;
      fonts = {
        serif = config.var.font;
        sansSerif = config.var.font;
        monospace = config.var.font;

        emoji = {
          package = pkgs.noto-fonts-color-emoji;
          name = "Noto Color Emoji";
        };
      };
    }
    # macOS draws its own cursor and icons, so nix-darwin's stylix has neither option.
    // lib.optionalAttrs (options.stylix ? cursor) {
      # Dolphin and other Qt/GTK apps have no icons without a theme.
      icons = {
        enable = true;
        package = pkgs.papirus-icon-theme;
        dark = "Papirus-Dark";
        light = "Papirus-Light";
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
        # Same for river, whose target sets the renamed `wayland.windowManager.river.settings`.
        stylix.targets.river.enable = false;
      }
    ];
  };
}
