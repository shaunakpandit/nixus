# techbase-lite with black-metal-immortal's limited palette: three accents from techbase-lite
# (string, keyword, number), and every other slot a neutral that sits between techbase-lite's own
# neutrals where immortal's gray sits between its own.
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = {
    base00 = "D4D4D4"; # normal_bg
    base01 = "C2C2C2"; # panel_bg
    base02 = "BDD6DF"; # float_bg_select
    base03 = "5F6078"; # comment_fg
    base04 = "55576E"; # quote_fg
    base05 = "202020"; # normal_fg
    base06 = "55576E";
    base07 = "202020";
    base08 = "B00000"; # number
    base09 = "3E404D";
    base0A = "0048C8"; # keyword
    base0B = "45763C"; # string
    base0C = "3E404D";
    base0D = "575870";
    base0E = "55576E";
    base0F = "5D5E76";
  };
  polarity = "light";
  wallpaper = {
    main = wallpapers.darkslateblue-light-horizontal;
    vertical = wallpapers.darkslateblue-light-vertical;
  };
  # Cursor: same as techbase-lite (see themes/techbase-lite.nix).
  ghostty = {
    cursor-color = "7799BB";
    cursor-text = "D4D4D4"; # normal_bg
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim with every color replaced the same way;
  # selection is techbase-lite's v_select, and diagnostics its error, info, warn and git_add_fg.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      variant = "light";
      trve = false;
      colors = {
        alt = "#b00000";
        alt_bg = "#bfcdd2";
        bg = "#d4d4d4";
        comment = "#5c5d75";
        constant = "#3e404d";
        fg = "#202020";
        func = "#575870";
        keyword = "#55576e";
        line = "#d4d4d4";
        number = "#3e404d";
        operator = "#505266";
        property = "#202020";
        string = "#45763c";
        type = "#0048c8";
        visual = "#a5c6f2";
        diag_red = "#d00000";
        diag_blue = "#0048a0";
        diag_yellow = "#f87737";
        diag_green = "#006000";
      };
    };
  };
}
