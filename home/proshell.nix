# proshell (packages/proshell.nix): launcher, mixer with equalizer, notifications, clipboard, system
# tiles, notes, recorder, Plex and a pomodoro in one box in the middle of the screen. It replaces
# mangobar, dunst, easyeffects and the two fuzzel pickers of home/mango. Import it beside
# home/profiles/desktop.nix; the host needs system/cliamp.nix for the Plex token.
{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  proshell = pkgs.callPackage ../packages/proshell.nix { };
  colors = config.lib.stylix.colors.withHashtag;
  # The buttons of mangobar (home/nightlight.nix, home/mangobar.nix, home/themeToggle.nix).
  bar = config.mangobar.settings;

  settings = (pkgs.formats.toml { }).generate "proshell.toml" {
    terminal = [ "ghostty" ];
    mixer = [ (lib.getExe pkgs.pavucontrol) ];
    colors = {
      background = colors.base00;
      foreground = colors.base05;
      # The theme's highlight; base0D stays gray in limited palettes (home/dunst.nix).
      accent = colors.base0B;
    };
    fonts = {
      code = config.stylix.fonts.monospace.name;
      directories = [ "${pkgs.ibm-plex}/share/fonts" ];
    };
    equalizer = {
      default = config.services.easyeffects.preset.output;
      profiles = lib.mapAttrs (
        name: preset: "${(pkgs.formats.json { }).generate "${name}.json" preset}"
      ) config.services.easyeffects.extraPresets;
    };
    music = {
      server = "http://${config.var.homelab.rama}:32400";
      token_file = osConfig.sops.secrets.plex_token.path;
    };
    power.log_out = "mmsg dispatch quit";
    system.tiles = [
      "wifi"
      "bluetooth"
      "power"
      "microphone"
      "quiet"
      "pomodoro"
      "recorder"
      "music"
      {
        label = "Night";
        command = bar."custom/nightlight".on-click;
        status = "${bar."custom/nightlight".exec} | grep -q 🌕";
      }
      {
        label = "Caffeine";
        command = bar."custom/caffeine".on-click;
        status = "systemctl --user is-active -q caffeine";
      }
      {
        label = "Theme";
        command = bar."custom/theme".on-click;
      }
      {
        label = "Picker";
        command = "hyprpicker -a";
        closes = true;
      }
    ];
  };

  # Both end with the session, and apps opened from the box outlive a restart of it.
  service = description: unit: command: {
    Unit = {
      Description = description;
      PartOf = [ unit ];
      After = [ unit ];
    };
    Service = {
      ExecStart = command;
      Restart = "on-failure";
      KillMode = "process";
    };
    Install.WantedBy = [ unit ];
  };
in
{
  services.mangobar.enable = lib.mkForce false;
  services.dunst.enable = lib.mkForce false;
  services.easyeffects.enable = lib.mkForce false;

  home.packages = [ proshell ];

  # A typo fails the build instead of showing up on the screen.
  xdg.configFile."proshell/config.toml".source = pkgs.runCommand "proshell-config.toml" { } ''
    ${lib.getExe proshell} config check ${settings}
    cp ${settings} $out
  '';

  wayland.windowManager.mango = {
    settings = {
      bindn = [
        "SUPER,SPACE,spawn,proshell toggle"
        "SUPER+SHIFT,c,spawn,proshell clipboard"
        "SUPER,u,spawn,proshell pomodoro"
        "SUPER,e,spawn,proshell equalizer next"
      ];
      # It animates itself.
      layer_rule = map (name: "no_animation:1,no_blur:1,no_shadow:1,layer_name:${name}") [
        "proshell"
        "proshell-popups"
        "proshell-strip"
      ];
    };
    # Text is in home/mango.
    autostart_sh = ''
      wl-paste --type image --watch cliphist store &
    '';
  };

  # Rereads its settings when they change, so a new theme needs no restart.
  systemd.user.services = {
    proshell = service "proshell" config.wayland.systemd.target (lib.getExe proshell);
    proshell-equalizer =
      service "Equalizer" "wireplumber.service"
        "${lib.getExe proshell} equalizer run";
  };
}
