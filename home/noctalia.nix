# Noctalia, a full desktop shell: bar, control center, audio mixer, notifications, OSD, launcher and
# clipboard history in place of mangobar, dunst, fuzzel and cliphist. Import it beside
# home/profiles/desktop.nix; home/mango/default.nix points its keys here. swayidle and swaybg stay.
# Styled after https://github.com/kebabzter/isle: one floating island at the top left that the panels open under.
{
  config,
  lib,
  ...
}:
let
  colors = config.lib.stylix.colors.withHashtag;
  sysmon = stat: {
    type = "sysmon";
    inherit stat;
    visualization = "none";
  };
  islandMargin = 10;
  # Panels, toasts and volume popups open at this distance from the left edge and from the island.
  underIsland = {
    position = "top_left";
    offset_x = islandMargin;
    offset_y = islandMargin;
    border = false;
  };
  group = {
    fill = "surface";
    opacity = config.var.opacity.bar;
    radius = 14;
  };
in
{
  services.mangobar.enable = lib.mkForce false;
  services.dunst.enable = lib.mkForce false;
  programs.fuzzel.enable = lib.mkForce false;
  # Only one client can hold an output's gamma, and Noctalia's night light needs it.
  systemd.user.services.wl-gammarelay.Install.WantedBy = lib.mkForce [ ];

  xdg.dataFile."noctalia/plugins/timer".source = ../dots/noctalia/timer;

  programs.noctalia = {
    enable = true;
    systemd.enable = true;

    customPalettes.stylix.dark = lib.mapAttrs (_: lib.mkForce) {
      # Stylix uses base0D, which limited-palette themes keep gray (home/dunst.nix).
      mPrimary = colors.base0B;
      # A shade lighter than the windows, so the island stands out without a border.
      mSurface = colors.base01;
      mSurfaceVariant = colors.base02;
      mHover = colors.base03;
      mOnHover = colors.base05;
    };

    settings = {
      shell = {
        # Otherwise apps opened from the launcher die with the service on every rebuild or theme toggle.
        launch_apps_as_systemd_services = true;
        button_borders = false;
        input_borders = false;
        popup_borders = false;
        card_borders = false;
        show_close_buttons = false;

        panel = {
          borders = false;
          # Attached panels copy the bar's opacity, and the bar behind the island is invisible.
          launcher_placement = "floating";
          launcher_position = "top_left";
          clipboard_placement = "floating";
          clipboard_position = "top_left";
          control_center_placement = "floating";
          control_center_position = "top_left";
          session_placement = "floating";
          session_position = "top_left";
          floating_offset = islandMargin;
        };

        launcher = {
          layout = "simple";
          categories = false;
          compact = true;
          show_icons = false;
          dmenu.entry = {
            projects = {
              label = "Projects";
              prefix = "p";
              glyph = "folder";
              command = "find ~/dev -mindepth 1 -maxdepth 1 -type d -printf '%P\\n'";
              exec = "ghostty --working-directory=\"$HOME/dev/\"{selection}";
            };
            pdfs = {
              label = "PDFs";
              prefix = "pdf";
              glyph = "file";
              command = "find ~/Documents ~/Downloads -iname '*.pdf' 2>/dev/null";
              exec = "xdg-open {selection}";
            };
            timer = {
              label = "Timer, in minutes";
              prefix = "timer";
              glyph = "clock";
              freeform = true;
              exec = "noctalia msg plugin nixus/timer:service all start {query}";
            };
          };
        };
      };

      # As in home/fuzzel.nix.
      keybinds = {
        up = [
          "up"
          "ctrl+k"
        ];
        down = [
          "down"
          "ctrl+j"
        ];
      };

      wallpaper.enabled = false;
      lockscreen.enabled = false;
      nightlight.temperature_night = 4000;
      # The default pulls unpinned plugin code from git at startup and every 6 hours.
      plugins.auto_update = "none";
      plugins.enabled = [ "nixus/timer" ];
      notification = underIsland;
      osd = underIsland;

      bar.default = {
        position = "top";
        # margin_ends insets both ends alike, so a narrow bar could only sit in the centre. The bar
        # spans the screen unseen instead, and the group at its left end is the island.
        background_opacity = 0.0;
        shadow = false;
        font_family = config.stylix.fonts.monospace.name;
        thickness = 32;
        capsule_thickness = 1.0;
        padding = 0;
        margin_edge = islandMargin;
        margin_ends = islandMargin;
        widget_spacing = 10;
        start = [
          "group:island"
          "group:system"
        ];
        center = [ ];
        end = [ ];
        capsule_group = [
          (
            group
            // {
              id = "island";
              padding = 14;
              # What comes and goes sits last, so the rest never moves.
              members = [
                "workspaces"
                "clock"
                "date"
                "cpu"
                "memory"
                "volume"
                "network"
                "battery"
                "timer"
                "audio_visualizer"
                "media"
                "notifications"
                "tray"
              ];
            }
          )
          # Folded to one glyph; the rest slides out on hover.
          (
            group
            // {
              id = "system";
              members = [
                "control-center"
                "temperature"
                "disk"
                "nightlight"
                "theme" # home/themeToggle.nix
              ];
              accordion = true;
            }
          )
        ];
      };

      widget = {
        workspaces = {
          active_pill_size = 1.0;
          capsule_radius = 4;
          focused_color = "on_surface";
          occupied_color = "surface_container";
          empty_color = "surface";
        };
        media = {
          hide_album_art = true;
          hide_when_idle = true;
          max_length = 160;
        };
        volume.peek = true;
        network.peek = true;
        notifications.hide_when_no_unread = true;
        timer.type = "nixus/timer:widget";
        date = {
          type = "clock";
          format = "{:%a %d}";
          color = "on_surface_variant";
        };
        clock.format = "{:%H:%M}";
        # Room for "100%", so the island doesn't twitch.
        cpu = sysmon "cpu_usage" // {
          label_min_width = 34;
        };
        memory = sysmon "ram_used";
        disk = sysmon "disk_used";
        temperature = sysmon "cpu_temp";
        # The default click toggles a sunset schedule, which needs a location.
        nightlight.actions.left = "nightlight-force-toggle";
      };
    };
  };
}
