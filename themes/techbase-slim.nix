# techbase with black-metal-immortal's limited palette: three accents from techbase (string,
# keyword, number), and every other slot a neutral that sits between techbase's own neutrals where
# immortal's gray sits between its own.
# base0B is the highlight (mango's focus border).
{ wallpapers }:
{
  scheme = {
    base00 = "191D23"; # normal_bg
    base01 = "1B1F25"; # panel_bg
    base02 = "1F242D"; # float_bg_select
    base03 = "474B65"; # comment_fg
    base04 = "7E8193"; # quote_fg
    base05 = "CCD5E5"; # normal_fg
    base06 = "7E8193";
    base07 = "CCD5E5";
    base08 = "B85B53"; # number
    base09 = "9FA5B6";
    base0A = "A9B9EF"; # keyword
    base0B = "74BAA8"; # string
    base0C = "9FA5B6";
    base0D = "75788B";
    base0E = "7E8193";
    base0F = "50546D";
  };
  polarity = "dark";
  wallpaper = {
    main = wallpapers.darkslateblue-dark-horizontal;
    vertical = wallpapers.darkslateblue-dark-vertical;
  };
  # Cursor: https://github.com/mcauley-penney/techbase.nvim/blob/d5a512548fe37d3c7624ab1d5f7df7326ff6965b/lua/techbase/palettes/techbase.lua#L21
  ghostty = {
    cursor-color = "5DCD9A"; # cursor
    cursor-text = "191D23"; # normal_bg
  };
  ansi."6" = "base0B";
  # https://github.com/metalelf0/black-metal-theme-neovim with every color replaced the same way;
  # diagnostics use techbase's error, info, warn and git_add_fg.
  nvim = {
    plugin = "black-metal-theme-neovim";
    module = "black-metal";
    options = {
      theme = "immortal";
      colors = {
        alt = "#b85b53";
        alt_bg = "#1d2229";
        bg = "#191d23";
        comment = "#575a72";
        constant = "#9fa5b6";
        fg = "#ccd5e5";
        func = "#75788b";
        keyword = "#7e8193";
        line = "#191d23";
        number = "#9fa5b6";
        operator = "#86899b";
        property = "#ccd5e5";
        string = "#74baa8";
        type = "#a9b9ef";
        visual = "#474b65";
        diag_red = "#f71735";
        diag_blue = "#1a8c9b";
        diag_yellow = "#ffa630";
        diag_green = "#9fdacc";
      };
    };
  };
}
