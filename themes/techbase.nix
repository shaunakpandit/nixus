# Ported from https://github.com/mcauley-penney/techbase.nvim/blob/d5a512548fe37d3c7624ab1d5f7df7326ff6965b/lua/techbase/palettes/techbase.lua
# Comments name the upstream palette field; the slots follow upstream's own extra/ghostty/techbase.
{ wallpapers }:
{
  scheme = {
    base00 = "191D23"; # normal_bg
    base01 = "1B1F25"; # panel_bg
    base02 = "1F242D"; # float_bg_select
    base03 = "474B65"; # comment_fg
    base04 = "7E8193"; # quote_fg
    base05 = "CCD5E5"; # normal_fg
    base06 = "D6DDEA"; # float_fg
    base07 = "D6DDEA"; # float_fg
    base08 = "F71735"; # error
    base09 = "B85B53"; # number
    base0A = "E9B872"; # search
    base0B = "74BAA8"; # string
    base0C = "1A8C9B"; # info
    base0D = "A9B9EF"; # keyword
    base0E = "BCB6EC"; # constant
    base0F = "B09884"; # operator
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.darkslateblue-dark-horizontal;
    vertical = wallpapers.darkslateblue-dark-vertical;
  };
  # Cursor: pink from https://brand.hackernoon.com/visual-assets/color-palettes
  ghostty = {
    cursor-color = "5DCD9A"; # cursor
    cursor-text = "191D23"; # normal_bg
  };
}
