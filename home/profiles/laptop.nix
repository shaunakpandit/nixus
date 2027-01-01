# Personal laptops running mango. Pair with system/profiles/laptop.nix.
{ config, ... }:
{
  imports = [
    ./desktop.nix
    ../mango/dashboard.nix
    ../nightlight.nix
    ../games/chess.nix
    ../vnc.nix
  ];

  # Saves battery over the shared 240.
  programs.cava.settings.general.framerate = 60;

  mytools.gowifi.enable = true;
  mytools.gostartools.enable = true;

  wayland.windowManager.mango.settings = {
    # clichat as a tall narrow window: sizes <= 1 are fractions of the monitor; no offsets means centered.
    # Width tracks the font: 11pt in 0.3 of a panel 1920 wide fits about 60 columns, the chat's full layout.
    window_rule = [ "is_named_scratchpad:1,width:0.3,height:0.8,title:clichat-scratch" ];
    bindn = [
      "SUPER+SHIFT,s,toggle_named_scratchpad,none,clichat-scratch,ghostty --title=clichat-scratch --font-size=11 -e ${config.home.homeDirectory}/dev/clichat/clichat"
    ];
  };
}
