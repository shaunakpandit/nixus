{ wallpapers }:
{
  # https://github.com/tinted-theming/schemes/blob/spec-0.11/base16/black-metal-immortal.yaml
  # base0B is the highlight (mango's focus border).
  scheme = "black-metal-immortal";
  polarity = "dark";
  wallpaper = {
    main = wallpapers.shiri2;
    wide = wallpapers.glass;
  };
  # Bright pink; hacker green also contrasts well: color = "00ED8A".
  # https://brand.hackernoon.com/visual-assets/color-palettes
  ghostty = {
    cursor-color = "F274B1";
    cursor-text = "000000";
    selection-background = "333333";
  };
  ansi."6" = "base0B";
  nvim = ''require("plugins.blackmetal")'';
}
