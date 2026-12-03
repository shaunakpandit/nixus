# darkmetal-proton's accents rebuilt on Pantone Emerald 17-5641, 009473
# (https://www.pantone.com/articles/color-of-the-year/color-of-the-year-2013): the emerald itself
# is the highlight, strings and cursor (`recolor` in themes/derive.py).
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = "black-metal-immortal";
  colors = {
    base08 = "46C5D8";
    base0A = "0BBE95";
    base0B = "009473";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.darkgray-dark-horizontal;
    vertical = wallpapers.darkgray-dark-vertical;
  };
  ghostty = {
    cursor-color = "009473";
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
        alt = "#46c5d8";
        string = "#009473";
        type = "#0bbe95";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        visual = "#333333";
      };
    };
  };
}
