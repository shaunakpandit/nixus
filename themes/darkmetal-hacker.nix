# darkmetal-proton's accents rebuilt on Whole Foods green 00674B
# (https://brandpalettes.com/whole-foods-color-codes/ and others; no official source): the green
# itself is the highlight, strings and cursor (`recolor` in themes/derive.py).
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = "black-metal-immortal";
  colors = {
    base08 = "079AA7";
    base0A = "048F69";
    base0B = "00674B";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.glass;
    wide = wallpapers.glass;
  };
  ghostty = {
    cursor-color = "00674B";
    cursor-text = "000000";
    selection-background = "333333";
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim, with black-metal-immortal's overrides
  # and the same three accents.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      colors = {
        alt = "#079aa7";
        string = "#00674b";
        type = "#048f69";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        visual = "#333333";
      };
    };
  };
}
