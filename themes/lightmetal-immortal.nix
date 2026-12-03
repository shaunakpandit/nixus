# Negative of black-metal-immortal on techbase-lite's background: every color keeps its hue and
# saturation, and its lightness L becomes L_bg * (1 - L), so black lands on D4D4D4.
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
    base08 = "608989";
    base09 = "474747";
    base0A = "6A7F94";
    base0B = "395571";
    base0C = "474747";
    base0D = "636363";
    base0E = "555555";
    base0F = "9B9B9B";
  };
  polarity = "light";
  wallpaper = {
    main = wallpapers.cadetblue-light-horizontal;
    vertical = wallpapers.cadetblue-light-vertical;
  };
  # Cursor: negative of black-metal-immortal's pink F274B1 (see themes/black-metal-immortal.nix).
  ghostty = {
    cursor-color = "740B3E";
    cursor-text = "D4D4D4";
    selection-background = "AAAAAA";
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim, with every color the negative of
  # black-metal-immortal's (including its overrides there).
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      variant = "light";
      trve = false;
      colors = {
        alt = "#4c6186";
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
        string = "#395571";
        type = "#6a7f94";
        visual = "#aaaaaa";
        diag_red = "#683131";
        diag_blue = "#555555";
        diag_yellow = "#623813";
        diag_green = "#243e3a";
      };
    };
  };
}
