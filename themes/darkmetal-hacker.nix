# darkmetal-proton with its accents and cursor turned from Proton's purple to Whole Foods green
# 00674B (https://brandpalettes.com/whole-foods-color-codes/ and others; no official source):
# each keeps its lightness and saturation (`turn` in themes/derive.py).
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = "black-metal-immortal";
  colors = {
    base08 = "86ADCB";
    base0A = "57F2DE";
    base0B = "9FFBE4";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.glass;
    wide = wallpapers.glass;
  };
  ghostty = {
    cursor-color = "4AFFCE";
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
        alt = "#86adcb";
        string = "#9ffbe4";
        type = "#57f2de";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        visual = "#333333";
      };
    };
  };
}
