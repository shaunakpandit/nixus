# black-metal-immortal with its three accents swapped for purples from the Proton Pass icon:
# https://github.com/ProtonMail/WebClients/blob/main/applications/pass/src/favicon.svg
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = "black-metal-immortal";
  colors = {
    base08 = "C486CB";
    base0A = "8B57F2";
    base0B = "B39FFB";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.darkorchid-dark-horizontal;
    vertical = wallpapers.darkorchid-dark-vertical;
  };
  # Cursor: Proton's brand purple, the icon gradient's first stop (favicon.svg above).
  ghostty = {
    cursor-color = "6D4AFF";
    cursor-text = "000000";
    selection-background = "333333";
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim, with black-metal-immortal's overrides
  # and the same three purples.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      colors = {
        alt = "#c486cb";
        string = "#b39ffb";
        type = "#8b57f2";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        visual = "#333333";
      };
    };
  };
}
