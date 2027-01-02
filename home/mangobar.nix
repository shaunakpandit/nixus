{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  c = config.lib.stylix.colors;
  json = pkgs.formats.json { };
  signal = 9;
  # #RRGGBBAA, with the alpha from var.opacity.bar.
  background = "#${c.base00}${
    lib.toLower (
      lib.fixedWidthString 2 "0" (lib.toHexString (builtins.floor (config.var.opacity.bar * 255)))
    )
  }";

  # Prints the caffeine state for the bar, or flips it with `toggle`.
  caffeine = pkgs.writeShellApplication {
    name = "caffeine";
    runtimeInputs = [
      pkgs.systemd
      pkgs.procps
    ];
    text = ''
      if [ "''${1:-}" = toggle ]; then
        if systemctl --user is-active -q caffeine; then
          systemctl --user stop caffeine
        else
          systemctl --user start caffeine
        fi
        pkill -RTMIN+${toString signal} mangobar || true
      elif systemctl --user is-active -q caffeine; then
        echo "☕"
      else
        echo "💤"
      fi
    '';
  };
in
{
  imports = [ inputs.mangobar.homeManagerModules.default ];

  # The upstream option is a plain attrs (shallow merge); this one concatenates lists like
  # programs.waybar.settings, so features such as nightlight.nix can add modules.
  options.mangobar.settings = lib.mkOption {
    inherit (json) type;
    default = { };
  };

  config = {
    home.packages = with pkgs; [
      jq
    ];

    services.mangobar = {
      enable = true;
      # Bottom anchoring, one rounded #bar background, no brightness without a backlight;
      # the window module can show the focused app's icon.
      package = inputs.mangobar.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          ../packages/mangobar-floating-bottom.patch
          ../packages/mangobar-window-icon.patch
        ];
      });
      inherit (config.mangobar) settings;
    };

    # The upstream service only restarts on config.jsonc changes.
    systemd.user.services.mangobar = lib.mkIf config.services.mangobar.enable {
      Unit.X-Restart-Triggers = [ config.xdg.configFile."mangobar/style.css".source ];
      # mangobar exits 15 on SIGTERM, so every switch and shutdown marked the unit failed.
      Service.SuccessExitStatus = [ 15 ];
    };

    # Caffeine: while running, swayidle's screen-off and suspend never fire (home/idleSuspend.nix).
    systemd.user.services.caffeine = {
      # Bound to the session: after a compositor restart wlinhibit spins on a dead connection
      # while the bar still shows it active.
      Unit = {
        Description = "Hold a Wayland idle inhibitor";
        PartOf = [ config.wayland.systemd.target ];
        After = [ config.wayland.systemd.target ];
      };
      Service.ExecStart = lib.getExe' pkgs.wlinhibit "wlinhibit";
    };

    mangobar.settings = {
      position = "bottom";
      height = 24;

      modules-left = [
        "workspaces"
        "layout"
        "window"
      ];

      modules-center = [
        "clock"
        "cpu"
        "custom/memory"
      ];

      # Split so modules from other files (e.g. nightlight.nix) land after backlight.
      modules-right = lib.mkMerge [
        (lib.mkBefore [
          "network"
          "pulseaudio"
          "backlight"
          "custom/caffeine"
        ])
        (lib.mkAfter [
          "custom/disk"
          "custom/temperature"
          "battery"
        ])
      ];

      workspaces = {
        hide-empty = false;
        on-click = "activate";
        on-click-right = "toggle";
        overview-label = "OVERVIEW";
      };

      window = {
        icon = true;
        icon-size = 20;
      };

      clock.format = "%Y-%m-%d %H:%M";

      cpu = {
        interval = 1;
        format = "{usage}% 󰻠";
      };

      network = {
        interval = 1;
        format = "{essid}   {ipaddr}";
        format-alt = "{essid}   {down} {up}";
      };

      pulseaudio.format = "{volume}% {icon}";
      backlight.format = "{percent}% {icon}";

      "custom/caffeine" = {
        exec = lib.getExe caffeine;
        on-click = "${lib.getExe caffeine} toggle";
        inherit signal;
      };

      # The built-in memory module only has a percentage; this matches waybar's used GiB.
      "custom/memory" = {
        exec = "${pkgs.writeShellScript "bar-memory" ''
          ${lib.getExe pkgs.gawk} '/^MemTotal/ { t = $2 } /^MemAvailable/ { a = $2 } END { printf "%.2fGB 󰍛\n", (t - a) / 1048576 }' /proc/meminfo
        ''}";
        interval = 1;
      };

      "custom/disk" = {
        exec = "${pkgs.writeShellScript "bar-disk" "${pkgs.coreutils}/bin/df -h --output=used / | ${lib.getExe pkgs.gawk} 'NR == 2 { print $1 }'"}";
        interval = 60;
      };

      # Desktops (d4080) have no ACPI thermal zone; fall back to the CPU's own sensor.
      "custom/temperature" = {
        exec = "${pkgs.writeShellScript "bar-temperature" ''
          sensor=/sys/class/thermal/thermal_zone0/temp
          for hwmon in /sys/class/hwmon/hwmon*; do
            [ -e "$sensor" ] && break
            case $(< "$hwmon/name") in k10temp | coretemp) sensor=$hwmon/temp1_input ;; esac
          done
          echo $(( $(< "$sensor") / 1000 ))°C
        ''}";
        interval = 5;
      };
    };

    xdg.configFile."mangobar/style.css".text = ''
      * {
        font-family: "${config.stylix.fonts.monospace.name}";
        font-size: 14px;
        color: #${c.base05};
        background: none;
        padding: 0px 5px;
        margin: 0px;
        border-radius: 0;
      }
      /* margin-top is the gap under the bottom bar; left/right inset it from the screen edges. */
      #bar {
        background: ${background};
        margin: 8px 12px;
        /* clamped to half the height: a pill. mangobar drops the sign, so -1 means 1px. */
        border-radius: 100px;
      }
      #bar.sel {
        background: ${background};
      }
      #tags {
        padding: 0px 6px;
      }
      #tags.active {
        color: #${c.base0B};
      }
      #tags.urgent {
        background: #${c.base08};
        color: #${c.base00};
      }
    '';
  };
}
