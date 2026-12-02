{
  config,
  osConfig,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  c = config.lib.stylix.colors;
in
{
  imports = [ inputs.mangowm.hmModules.mango ];

  home.packages = with pkgs; [
  ];

  home.sessionVariables = {
    WLR_RENDERER = "vulkan";
  };

  # see https://github.com/mangowm/mango/blob/586ee8e6991e67cc1e76a84804bce7c861e0c9bb/nix/hm-modules.nix
  # for definition
  wayland.windowManager.mango = {
    enable = true;
    # the patched build from system/mango.nix
    inherit (osConfig.programs.mango) package;

    systemd.variables = [
      "--all"
    ];

    settings = {
      bind = [
        "SUPER,r,reload_config"
        "SUPER,q,killclient,"
        "SUPER+ALT,h,spawn,systemctl suspend"
        "SUPER,F1,spawn,wlr-randr --off"
        "SUPER,F2,spawn,wlr-randr --on"
        "SUPER,o,togglejump"

        # "SUPER,i,toggle_scratchpad"
        # "SUPER,s,minimized"
        # "SUPER+SHIFT,s,restore_minimized"

        "SUPER+SHIFT,F,togglefullscreen"
        "SUPER,f,togglemaximizescreen"
        "SUPER,t,togglefloating"
        "SUPER+SHIFT,t,centerwin"

        "SUPER,SPACE,spawn,fuzzel"
        "SUPER+SHIFT,c,spawn_shell,cliphist list | fuzzel -d --prompt=\"copy: \" | cliphist decode | wl-copy"
        "SUPER+SHIFT,w,spawn_shell,fuzzel -d --lines=0 --prompt=\"google: \" | xargs -I {} xdg-open \"https://google.com/search?q={}\""
        "SUPER+SHIFT,r,spawn_shell,fuzzel -d --lines=0 --prompt=\"homemanager: \" | xargs -I {} xdg-open \"https://home-manager-options.extranix.com/?query={}&release=master\""
        "SUPER+SHIFT,e,spawn_shell,fuzzel -d --lines=0 --prompt=\"nix: \" | xargs -I {} xdg-open \"https://search.nixos.org/options?channel=unstable&query={}\""

        "SUPER,Return,spawn,ghostty"
        "SUPER,b,spawn,librewolf"
        "SUPER+SHIFT,b,spawn,librewolf --private-window"
        "SUPER+SHIFT,m,spawn,ghostty -e btop"

        "SUPER+CTRL,h,scroller_stack,left"
        "SUPER+CTRL,j,scroller_stack,down"
        "SUPER+CTRL,k,scroller_stack,up"
        "SUPER+CTRL,l,scroller_stack,right"
        "SUPER,h,focusdir,left"
        "SUPER,j,focusdir,down"
        "SUPER,k,focusdir,up"
        "SUPER,l,focusdir,right"
        "SHIFT+CTRL,h,focusmon,left"
        "SHIFT+CTRL,l,focusmon,right"

        "SUPER,1,view,1"
        "SUPER,2,view,2"
        "SUPER,3,view,3"
        "SUPER,4,view,4"
        "SUPER,5,view,5"

        "SUPER+SHIFT,n,switch_layout"
        # "SUPER+SHIFT,s,switch_layout,scroller"

        "SUPER+SHIFT,1,tagsilent,1"
        "SUPER+SHIFT,2,tagsilent,2"
        "SUPER+SHIFT,3,tagsilent,3"
        "SUPER+SHIFT,4,tagsilent,4"
        "SUPER+SHIFT,5,tagsilent,5"

        "SUPER+SHIFT,h,exchange_client,left"
        "SUPER+SHIFT,j,exchange_client,down"
        "SUPER+SHIFT,k,exchange_client,up"
        "SUPER+SHIFT,l,exchange_client,right"

        "SUPER,left,resizewin,-10,0"
        "SUPER,right,resizewin,10,0"

        "NONE,XF86MonBrightnessUp,spawn,brightnessctl s +2%"
        "SHIFT,XF86MonBrightnessUp,spawn,brightnessctl s 100%"
        "NONE,XF86MonBrightnessDown,spawn,brightnessctl s 2%-"
        "SHIFT,XF86MonBrightnessDown,spawn,brightnessctl s 1%"
        "SHIFT,F4,spawn,wpctl set-volume @DEFAULT_SINK@ 5%+"
        "SHIFT,F3,spawn,wpctl set-volume @DEFAULT_SINK@ 5%-"
        "NONE,XF86AudioRaiseVolume,spawn,wpctl set-volume @DEFAULT_SINK@ 5%+"
        "NONE,XF86AudioLowerVolume,spawn,wpctl set-volume @DEFAULT_SINK@ 5%-"
        "NONE,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_SINK@ toggle"
        "SHIFT,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_SOURCE@ toggle"
        "SUPER+SHIFT,p,spawn,playerctl play-pause"

        "SUPER+SHIFT,Return,toggle_named_scratchpad,none,term-scratch,ghostty --title=term-scratch -e sh -lc 'tmux new-session -A -s temp -n scratch'"
        "SUPER,m,toggle_named_scratchpad,none,btop-scratch,ghostty --title=btop-scratch -e btop"
        "SUPER,slash,toggle_named_scratchpad,none,yazi-scratch,ghostty --title=yazi-scratch -e yazi"
        "SUPER,p,toggle_named_scratchpad,none,cliamp-scratch,ghostty --title=cliamp-scratch -e cliamp"
        "SUPER,n,toggle_named_scratchpad,none,notes-scratch,ghostty --title=notes-scratch -e sh -lc 'tmux new-session -A -s notes -c \"$HOME/notes\" nvim'"
        "SUPER+SHIFT,s,toggle_named_scratchpad,none,clichat-scratch,ghostty --title=clichat-scratch -e ${config.home.homeDirectory}/dev/clichat/clichat"
      ];
      mousebind = [
        "SUPER,btn_left,moveresize,curmove"
        "SUPER,btn_right,moveresize,curresize"
      ];

      window_rule = [
        "is_named_scratchpad:1,width:1000,height:700,title:yazi-scratch"
        "is_named_scratchpad:1,width:1000,height:700,title:cliamp-scratch"
        "is_named_scratchpad:1,width:1000,height:700,title:term-scratch"
        "is_named_scratchpad:1,width:1000,height:700,title:btop-scratch"
        "is_named_scratchpad:1,width:1000,height:700,title:notes-scratch"
        # tall narrow chat window: sizes <= 1 are fractions of the monitor, and no offsets means centered
        "is_named_scratchpad:1,width:0.35,height:0.9,title:clichat-scratch"
        "monitor:eDP-1,title:newsboat-2,is_floating:1,tags:2,offset_x:-95,offset_y:78,width:813,height:966"
        "monitor:eDP-1,title:btop-2,is_floating:1,tags:2,offset_x:90,offset_y:-80,width:980,height:568"
        "monitor:eDP-1,title:cava-2,is_floating:1,tags:2,offset_x:73,offset_y:80,width:692,height:273"
        "monitor:model:AW3225QF,app_id:starcitizen.exe"
        "monitor:model:AW3225QF,vrr_only_fullscreen:1"
      ];

      # overview
      enable_hotarea = 0;
      overview_gap_outer = 5;

      # fullscreen video players often don't set an idle inhibitor themselves
      idle_inhibit_when_fullscreen = 1;

      # see https://mangowm.github.io/docs/configuration/monitors#tearing-game-mode
      allow_tearing = 1;
      # see https://mangowm.github.io/docs/configuration/monitors#hdr
      hdr_depth = 2;

      # layout rules
      new_is_master = 0;
      # scrolling layout rules
      scroller_structs = 5;
      scroller_default_proportion = 0.5;
      scroller_default_proportion_single = 1.0;

      # share scratchpads across monitors
      scratchpad_cross_monitor = 1;

      # key repeat rates
      repeat_rate = 70;
      repeat_delay = 200;

      # trackpad/nub feel
      trackpad_natural_scrolling = 1;
      mouse_accel_profile = 1;
      mouse_accel_speed = 0.2;

      # remap ctrl and tab keys
      xkb_rules_layout = "us";
      xkb_rules_options = "${config.var.remap}";

      # visual styles
      border_px = 2;
      blur = 1;
      blur_layer = 1;
      # translucent windows flicker on the AW3225QF at 240 Hz (NVIDIA); keep them opaque (t14 overrides)
      focused_opacity = lib.mkDefault 1.0;
      unfocused_opacity = lib.mkDefault 1.0;
      cursor_size = config.stylix.cursor.size;
      cursor_theme = config.stylix.cursor.name;
      border_color = "0x${c.base00}ff";
      maximized_screen_color = "0x${c.base00}ff";
      focus_color = "0x${c.base0B}ff";
      urgent_color = "0x${c.base08}ff";

      animation_duration_open = 500;
      animation_curve = {
        open = "0.175, 0.885, 0.2, 1.215";
      };

      # see https://mangowm.github.io/docs/configuration/miscellaneous#system--hardware
      # ignore scale in games
      xwayland_ignore_scale = 1;

      monitor_rule = [
        "name:eDP-1, scale:1"
        "model:27GN950, width:3840, height:2160, refresh:144, hdr:1, x:0, y:0, rr:3, vrr:1"
        # desktop VRR makes the QD-OLED flicker on every frame-rate change; the vrr_only_fullscreen window rule turns it on for games
        "model:AW3225QF, width:3840, height:2160, scale: 1.25, refresh:239.99, hdr:1, vrr:0, x:2160, y:0"
      ];

      tag_rule = [
        "id:1,layout_name:scroller"
        "id:2,layout_name:dwindle"
        "id:3,layout_name:right_tile"
        "id:4,layout_name:right_tile"
        # "id:1,monitor_model:AW3225QF, layout_name:right_tile"
        # "id:2,monitor_model:AW3225QF, layout_name:scroller"
        "id:1,monitor_model:27GN950, layout_name:dwindle"
        "id:2,monitor_model:27GN950, layout_name:dwindle"
      ];

      gesturebind = [
        "none,left,3,focusdir,left"
        "none,right,3,focusdir,right"
        "none,up,3,focusdir,up"
        "none,down,3,focusdir,down"
        "none,left,4,viewtoleft_have_client"
        "none,right,4,viewtoright_have_client"
        "none,up,4,toggleoverview"
        "none,down,4,toggleoverview"
      ];
    };

    autostart_sh = ''
        swaybg -i ${config.stylix.image} -m fill ${
          lib.concatStrings (
            lib.mapAttrsToList (
              output: monitor:
              "-o ${output} -i ${
                config.lib.theme.wallpaper.${monitor.wallpaper} or config.lib.theme.wallpaper.main
              } -m ${monitor.mode} "
            ) config.var.monitors
          )
        }&
        wl-paste --type text --watch cliphist store & 
      ghostty --title=cava-2 -e cava &
      ghostty --title=btop-2 -e btop &
      ghostty --title=newsboat-2 -e newsboat &
    '';
  };
}
