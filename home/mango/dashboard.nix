# Floating cava, btop, and newsboat on the laptop screen's tag 2, opened at login.
{
  wayland.windowManager.mango = {
    # Sizes <= 1 are fractions of the monitor, so the layout fits any laptop panel.
    settings.window_rule = [
      "monitor:eDP-1,title:newsboat-2,is_floating:1,tags:2,offset_x:-95,offset_y:78,width:0.4235,height:0.8945"
      "monitor:eDP-1,title:btop-2,is_floating:1,tags:2,offset_x:90,offset_y:-80,width:0.5105,height:0.526"
      "monitor:eDP-1,title:cava-2,is_floating:1,tags:2,offset_x:73,offset_y:80,width:0.3605,height:0.2528"
    ];
    autostart_sh = ''
      ghostty --title=cava-2 -e cava &
      ghostty --title=btop-2 -e btop &
      ghostty --title=newsboat-2 -e newsboat &
    '';
  };
}
