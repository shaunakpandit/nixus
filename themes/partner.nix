# A home-manager module restyling stylix with the dark/light partner (themes/pairs.nix) of `theme`.
# `themes` is osConfig.lib.themes. Used by the bar's toggle (home/themeToggle.nix) and home/followTerminal.nix.
{
  lib,
  themes,
  theme,
}:
let
  pairs = import ./pairs.nix;
  partners = pairs // lib.mapAttrs' (dark: light: lib.nameValuePair light dark) pairs;
  partner = themes.${partners.${theme}};
in
{
  lib.theme = lib.mkForce partner;
  stylix = {
    base16Scheme = partner.scheme;
    override = partner.colors;
    inherit (partner) polarity;
    image = partner.wallpaper.main;
  };
}
