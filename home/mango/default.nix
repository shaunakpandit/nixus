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
  inherit (config.var) opacity;
  inherit (config.lib.menu) ask;
  noctalia = config.programs.noctalia.enable;
  blurred =
    if
      lib.any (value: value < 1) [
        opacity.focused
        opacity.unfocused
        opacity.bar
      ]
    then
      1
    else
      0;
in
{
  imports = [ inputs.mangowm.hmModules.mango ];

  # Mango repeats a held press binding (repeat_delay) and the repeat survives suspend, so a press
  # binding that sleeps fires again the moment the machine wakes. On d4080 the second suspend,
  # mid-resume, hung the NVIDIA display until a power cycle.
  assertions =
    let
      inherit (config.wayland.windowManager.mango) settings;
      pressBindings = lib.filter (
        name: lib.hasPrefix "bind" name && !lib.hasInfix "r" (lib.removePrefix "bind" name)
      ) (lib.attrNames settings);
      sleeps =
        entry:
        builtins.match ".*systemctl (suspend|hibernate|hybrid-sleep|poweroff|reboot).*" entry != null;
      # Allowlist, so a new binding doesn't repeat unless someone decides it should.
      repeatable =
        entry:
        builtins.match "[^,]*,[^,]*,((focusdir|focusmon|resizewin|exchange_client|scroller_stack)(,.*)?|spawn,(brightnessctl s|wpctl set-volume) .*)" entry
        != null;
      repeating = lib.filter (entry: !repeatable entry) (lib.toList (settings.bind or [ ]));
    in
    [
      {
        assertion = !lib.any (name: lib.any sleeps (lib.toList settings.${name})) pressBindings;
        message = "home/mango/default.nix: a binding that suspends, hibernates or powers off must be a release binding (bindr), or key repeat fires it again on resume.";
      }
      {
        assertion = repeating == [ ];
        message = "home/mango/default.nix: these repeat while held (a held SUPER+q closes window after window); move them to bindn, or add the action to `repeatable` if repeating is the point: ${lib.concatStringsSep "; " repeating}";
      }
    ];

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
      # Held keys repeat after repeat_delay (200ms at 70/s), so only actions meant to repeat go here:
      # moving focus or windows, resizing, volume and brightness. See assertions.
      bind = [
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
      ];
      # Once per press: a held SUPER+q would close a window per repeat, SUPER+Return open a terminal per repeat.
      bindn = [
        "SUPER,r,reload_config"
        "SUPER,q,killclient,"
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

        "SUPER,SPACE,spawn,${if noctalia then "noctalia msg panel-toggle launcher" else "fuzzel"}"
        (
          if noctalia then
            "SUPER+SHIFT,c,spawn,noctalia msg panel-toggle clipboard"
          else
            "SUPER+SHIFT,c,spawn_shell,cliphist list | fuzzel -d --prompt=\"copy: \" | cliphist decode | wl-copy"
        )
        "SUPER+SHIFT,w,spawn_shell,${ask "google: "} | xargs -I {} xdg-open \"https://google.com/search?q={}\""
        "SUPER+SHIFT,r,spawn_shell,${ask "homemanager: "} | xargs -I {} xdg-open \"https://home-manager-options.extranix.com/?query={}&release=master\""
        "SUPER+SHIFT,e,spawn_shell,${ask "nix: "} | xargs -I {} xdg-open \"https://search.nixos.org/options?channel=unstable&query={}\""

        "SUPER,Return,spawn,ghostty"
        "SUPER,b,spawn,librewolf"
        "SUPER+SHIFT,b,spawn,librewolf --private-window"
        "SUPER+SHIFT,m,spawn,ghostty -e btop"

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

        "NONE,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_SINK@ toggle"
        "SHIFT,XF86AudioMute,spawn,wpctl set-mute @DEFAULT_SOURCE@ toggle"
        "SUPER+SHIFT,p,spawn,playerctl play-pause"

        "SUPER+SHIFT,Return,toggle_named_scratchpad,none,term-scratch,ghostty --title=term-scratch -e sh -lc 'tmux new-session -A -s temp -n scratch'"
        "SUPER,m,toggle_named_scratchpad,none,btop-scratch,ghostty --title=btop-scratch -e btop"
        "SUPER,slash,toggle_named_scratchpad,none,yazi-scratch,ghostty --title=yazi-scratch -e yazi"
        "SUPER,p,toggle_named_scratchpad,none,cliamp-scratch,ghostty --title=cliamp-scratch -e cliamp"
        "SUPER,n,toggle_named_scratchpad,none,notes-scratch,ghostty --title=notes-scratch -e sh -lc 'tmux new-session -A -s notes -c \"$HOME/notes\" nvim'"
      ]
      ++ lib.optionals noctalia [
        "SUPER,s,spawn,noctalia msg panel-toggle control-center"
        "SUPER,a,spawn,noctalia msg panel-toggle control-center audio"
      ];
      # On release, so key repeat can't queue a second sleep for the moment it wakes (see assertions).
      # With sleepAfterScreenOff, SIGUSR1 makes swayidle go idle now: screens off and the sleep timer
      # started, both undone by the next input (home/idle.nix). `sleep 1` waits out the SUPER/ALT
      # release, which counts as input.
      bindr = [
        (
          if config.var.sleepAfterScreenOff == null then
            "SUPER+ALT,h,spawn,systemctl ${config.var.idleSleep}"
          else
            "SUPER+ALT,h,spawn_shell,sleep 1; systemctl --user kill --kill-whom=main --signal=USR1 swayidle.service"
        )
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
        "monitor:model:AW3225QF,app_id:starcitizen.exe"
        "unfocused_opacity:1.0,title:.*YouTube.*"
        "unfocused_opacity:1.0,app_id:iptvnator"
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
      blur = blurred;
      blur_layer = blurred;
      focused_opacity = opacity.focused;
      unfocused_opacity = opacity.unfocused;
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
      # Noctalia animates its own panels; mango's layer animations on top tear them.
      layer_animations = lib.mkIf noctalia 0;

      # see https://mangowm.github.io/docs/configuration/miscellaneous#system--hardware
      # ignore scale in games
      xwayland_ignore_scale = 1;

      monitor_rule = [
        # One rule per output: mango applies the first match at startup but the last on reload.
        "name:eDP-1, scale:${toString (config.var.monitors.eDP-1.scale or 1)}"
        "model:27GN950, width:3840, height:2160, refresh:144, hdr:1, x:0, y:0, rr:3, vrr:1"
        "model:AW3225QF, width:3840, height:2160, scale: 1.25, refresh:239.99, hdr:1, vrr:2, x:2160, y:0"
      ];

      tag_rule = [
        "id:1,layout_name:scroller"
        "id:2,layout_name:dwindle"
        "id:3,layout_name:right_tile"
        "id:4,layout_name:right_tile"
        "id:1,monitor_model:AW3225QF,layout_name:dwindle"
        "id:2,monitor_model:AW3225QF,layout_name:dwindle"
        "id:3,monitor_model:AW3225QF,layout_name:scroller"
        "id:4,monitor_model:AW3225QF,layout_name:scroller"
        "id:5,monitor_model:AW3225QF,layout_name:scroller"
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

    autostart_sh = lib.mkIf (!noctalia) ''
      wl-paste --type text --watch cliphist store &
    '';
  };

  # A service, not autostart, so activation restarts it when the wallpaper changes (home/themeToggle.nix).
  systemd.user.services.swaybg = {
    Unit = {
      Description = "Wallpaper";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
    };
    Service = {
      ExecStart = "${lib.getExe pkgs.swaybg} -i ${config.stylix.image} -m fill ${
        lib.concatStrings (
          lib.mapAttrsToList (
            output: monitor:
            "-o ${lib.escapeShellArg output} -i ${
              config.lib.theme.wallpaper.${monitor.wallpaper} or config.lib.theme.wallpaper.main
            } -m ${monitor.mode} "
          ) config.var.monitors
        )
      }";
      Restart = "on-failure";
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
