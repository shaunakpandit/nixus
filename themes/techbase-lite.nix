# Ported from https://github.com/mcauley-penney/techbase.nvim/blob/d5a512548fe37d3c7624ab1d5f7df7326ff6965b/lua/techbase/palettes/sw1comm.lua
# Comments name the upstream palette field; each slot takes the same field as themes/techbase.nix.
# Upstream gives keyword and constant one color, so base0D and base0E match.
{ wallpapers }:
{
  scheme = {
    base00 = "D4D4D4"; # normal_bg
    base01 = "C2C2C2"; # panel_bg
    base02 = "BDD6DF"; # float_bg_select
    base03 = "5F6078"; # comment_fg
    base04 = "55576E"; # quote_fg
    base05 = "202020"; # normal_fg
    base06 = "282828"; # float_fg
    base07 = "282828"; # float_fg
    base08 = "D00000"; # error
    base09 = "B00000"; # number
    base0A = "DEB51D"; # search
    base0B = "45763C"; # string
    base0C = "0048A0"; # info
    base0D = "0048C8"; # keyword
    base0E = "0048C8"; # constant
    base0F = "C7A31A"; # operator
  };
  polarity = "light";
  wallpaper = {
    main = wallpapers.darkslateblue-light-horizontal;
    vertical = wallpapers.darkslateblue-light-vertical;
  };
  # Cursor: pink from https://brand.hackernoon.com/visual-assets/color-palettes
  # HackerNoon green 00ED8A / 000000, immortal 7799BB / 000000, techbase 5DCD9A / 191D23, techbase-lite FF0000 / D4D4D4.
  ghostty = {
    cursor-color = "7799BB"; # cursor
    cursor-text = "D4D4D4"; # normal_bg
  };
}
