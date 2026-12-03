# darkmetal-proton's accents rebuilt on Ferrari's rosso corsa D40000
# (https://en.wikipedia.org/wiki/Rosso_corsa): the red itself is the highlight, strings and cursor
# (`recolor` in themes/derive.py).
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = "black-metal-immortal";
  colors = {
    base08 = "E18E06";
    base0A = "FF4939";
    base0B = "D40000";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.darkgray-dark-horizontal;
    vertical = wallpapers.darkgray-dark-vertical;
  };
  ghostty = {
    cursor-color = "D40000";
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
        alt = "#e18e06";
        string = "#d40000";
        type = "#ff4939";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        visual = "#333333";
      };
    };
  };
}
