# Negative of darkmetal-proton on techbase-lite's background, as lightmetal-immortal is of
# black-metal-immortal: every color keeps its hue and saturation, and its lightness L becomes
# L_bg * (1 - L), so black lands on D4D4D4.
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
    base08 = "5F2B65";
    base09 = "474747";
    base0A = "360B8C";
    base0B = "140350";
    base0C = "474747";
    base0D = "636363";
    base0E = "555555";
    base0F = "9B9B9B";
  };
  polarity = "light";
  wallpaper = {
    main = wallpapers.darkorchid-light-horizontal;
    vertical = wallpapers.darkorchid-light-vertical;
  };
  opacity = {
    focused = 0.80;
    unfocused = 0.75;
    bar = 0.75;
  };
  # Cursor: negative of Proton's brand purple 6D4AFF (see themes/darkmetal-proton.nix).
  ghostty = {
    cursor-color = "1D0096";
    cursor-text = "D4D4D4";
    selection-background = "AAAAAA";
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim, with every color the negative of
  # darkmetal-proton's.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      variant = "light";
      trve = false;
      colors = {
        alt = "#5f2b65";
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
        string = "#140350";
        type = "#360b8c";
        visual = "#aaaaaa";
        diag_red = "#683131";
        diag_blue = "#555555";
        diag_yellow = "#623813";
        diag_green = "#243e3a";
      };
    };
  };
}
