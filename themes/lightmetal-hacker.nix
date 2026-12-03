# Negative of darkmetal-hacker on techbase-lite's background, as lightmetal-proton is of darkmetal-proton.
# The grays are negated as in lightmetal-proton; the three accents flip in perceptual (OKLCH)
# lightness instead, which lands them in lightmetal-proton's lightness range where HSL would
# make them glare (`negate_perceptual` in themes/derive.py).
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = {
    base00 = "D4D4D4";
    base01 = "C5C5C5";
    base02 = "B8B8B8";
    base03 = "AAAAAA";
    base04 = "555555";
    base05 = "343434";
    base06 = "555555";
    base07 = "343434";
    base08 = "011C20";
    base09 = "474747";
    base0A = "01291E";
    base0B = "014736";
    base0C = "474747";
    base0D = "636363";
    base0E = "555555";
    base0F = "9B9B9B";
  };
  polarity = "light";
  wallpaper = {
    main = wallpapers.darkgray-light-horizontal;
    vertical = wallpapers.darkgray-light-vertical;
  };
  opacity = {
    focused = 0.80;
    unfocused = 0.75;
    bar = 0.75;
  };
  # Cursor: negative of Pantone Emerald 009473 (see themes/darkmetal-hacker.nix).
  ghostty = {
    cursor-color = "014736";
    cursor-text = "D4D4D4";
    selection-background = "AAAAAA";
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim, with every color the negative of
  # darkmetal-hacker's.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      variant = "light";
      trve = false;
      colors = {
        alt = "#011c20";
        alt_bg = "#bfb3c9";
        bg = "#d4d4d4";
        comment = "#919191";
        constant = "#474747";
        fg = "#343434";
        func = "#636363";
        keyword = "#555555";
        line = "#d4d4d4";
        number = "#474747";
        operator = "#4e4c55";
        property = "#343434";
        string = "#014736";
        type = "#01291e";
        visual = "#aaaaaa";
        diag_red = "#683131";
        diag_blue = "#555555";
        diag_yellow = "#623813";
        diag_green = "#243e3a";
      };
    };
  };
}
