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
  # https://github.com/metalelf0/black-metal-theme-neovim
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      colors = {
        alt = "#5E77A3";
        alt_bg = "#1b161f";
        diag_red = "#c48282";
        diag_yellow = "#e8b589";
        diag_green = "#b4d4cf";
        # Upstream darkened this to #222222 in 2.2.0; keeps menus and search as they were.
        visual = "#333333";
      };
    };
  };
}
