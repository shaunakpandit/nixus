# proshell (packages/proshell.nix): launcher, mixer with equalizer, notifications, clipboard, system
# tiles, notes, recorder, Plex and a pomodoro in one box in the middle of the screen. It replaces
# mangobar, dunst, easyeffects and three fuzzel pickers of home/mango. Import it beside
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

  # Pixels of the panel's camera notch (apple,notch-height and apple,panel-cutout in the device tree).
  notch = lib.mapAttrs (_: pixels: builtins.ceil (pixels / config.var.monitors.eDP-1.scale)) {
    height = 74;
    width = 368;
  };

  settings = (pkgs.formats.toml { }).generate "proshell.toml" {
    terminal = [ "ghostty" ];
    mixer = [ (lib.getExe pkgs.pavucontrol) ];
    bar = {
      inherit (notch) height;
      notch = notch.width;
      output = "eDP-1";
    };
    searches = [
      {
        name = "Google";
        url = "https://www.google.com/search?q={}";
      }
      {
        name = "GitHub";
        url = "https://github.com/search?q={}";
      }
      {
        name = "NixOS options";
        url = "https://search.nixos.org/options?channel=unstable&query={}";
      }
      {
        name = "Nix packages";
        url = "https://search.nixos.org/packages?channel=unstable&query={}";
      }
      {
        name = "Home Manager";
        url = "https://home-manager-options.extranix.com/?query={}&release=master";
      }
    ];
    pickers = [
      {
        name = "Repos";
        list = ''
          gh repo list --limit 500 --json nameWithOwner,description,url \
            --jq '.[] | [.nameWithOwner, .description, .url] | @tsv'
        '';
        open = ''xdg-open "$1"'';
        # A terminal in the clone, which is made if there is none.
        alternate = ''
          folder=~/dev/''${1##*/}
          [ -d "$folder" ] || gh repo clone "$1" "$folder" && ghostty --working-directory="$folder"
        '';
      }
      {
        name = "PRs";
        list = ''
          for whose in --author --review-requested; do
            gh search prs --state open $whose @me --limit 100 --json title,repository,number,url \
              --jq '.[] | [.title, "\(.repository.nameWithOwner) #\(.number)", .url] | @tsv' || exit
          done
        '';
        open = ''xdg-open "$1"'';
      }
    ];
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
        "SUPER+SHIFT,w,spawn,proshell launcher web"
        "SUPER,g,spawn,proshell launcher repos"
        "SUPER+SHIFT,g,spawn,proshell launcher prs"
        "SUPER,u,spawn,proshell pomodoro"
        "SUPER,e,spawn,proshell equalizer next"
      ];
      # It animates itself.
      layer_rule = map (name: "no_animation:1,no_blur:1,no_shadow:1,layer_name:${name}") [
        "proshell"
        "proshell-popups"
        "proshell-bar"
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
