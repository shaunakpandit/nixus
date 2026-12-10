{ config, ... }:
{
  imports = [
    ./variables.nix
    ../../home/profiles/desktop.nix
    ../../home/mango/dashboard.nix
    ../../home/nightlight.nix
    ../../home/tradingview.nix
    ../../home/games/chess.nix
    ../../home/vnc.nix
  ];

  mytools.gowifi.enable = true;
  mytools.gostartools.enable = true;

  wayland.windowManager.mango.settings = {
    # clichat as a tall narrow window: sizes <= 1 are fractions of the monitor; no offsets means centered.
    # The smaller font fits about 60 columns, so the chat keeps its full layout scaled down.
    window_rule = [ "is_named_scratchpad:1,width:0.2,height:0.6,title:clichat-scratch" ];
    bindn = [
      "SUPER+SHIFT,s,toggle_named_scratchpad,none,clichat-scratch,ghostty --title=clichat-scratch --font-size=7.5 -e ${config.home.homeDirectory}/dev/clichat/clichat"
    ];
  };
  home.stateVersion = "26.11";
}
