# AeroSpace, the macOS tiling window manager, started at login by launchd. Grant it Accessibility
# access once (System Settings > Privacy & Security). Commands: https://nikitabobko.github.io/AeroSpace/commands
{
  config,
  lib,
  ...
}:
let
  open = app: "exec-and-forget open -n \"${app}\"";
  workspaces = map toString (lib.range 0 9);
  # macOS names the Sidecar screen "Sidecar Display (AirPlay)"; "ipad" covers a renamed one.
  sidecar = "sidecar|ipad";
in
{
  programs.aerospace = {
    enable = true;
    launchd.enable = true;

    settings = {
      enable-normalization-flatten-containers = true;
      enable-normalization-opposite-orientation-for-nested-containers = true;
      accordion-padding = 30;
      default-root-container-layout = "tiles";
      # Horizontal on wide monitors, vertical on tall ones.
      default-root-container-orientation = "auto";
      # The mouse follows focus to the new monitor or window.
      on-focused-monitor-changed = [ "move-mouse monitor-lazy-center" ];
      on-focus-changed = [ "move-mouse window-lazy-center" ];
      automatically-unhide-macos-hidden-apps = false;

      workspace-to-monitor-force-assignment = {
        "1" = "main";
        "8" = [
          sidecar
          "built-in"
          "secondary"
        ];
        "9" = [
          sidecar
          "secondary"
        ];
        "0" = [ "secondary" ];
      };

      key-mapping.preset = "qwerty";

      gaps = {
        inner = {
          horizontal = 5;
          vertical = 5;
        };
        outer = {
          left = 5;
          bottom = 5;
          top = 5;
          right = 5;
        };
      };

      mode.main.binding = {
        cmd-shift-g = open "${config.programs.ghostty.package}/Applications/Ghostty.app";
        cmd-shift-b = open "/Applications/Zen.app";
        cmd-shift-t = open "/Applications/Microsoft Teams.app";

        cmd-slash = "layout tiles horizontal vertical";
        cmd-comma = "layout accordion horizontal vertical";
        cmd-t = "layout floating tiling";

        cmd-h = "focus left";
        cmd-j = "focus down";
        cmd-k = "focus up";
        cmd-l = "focus right";

        cmd-shift-h = "move left";
        cmd-shift-j = "move down";
        cmd-shift-k = "move up";
        cmd-shift-l = "move right";

        cmd-minus = "resize smart -50";
        cmd-equal = "resize smart +50";

        cmd-tab = "workspace-back-and-forth";
        cmd-shift-tab = "move-workspace-to-monitor --wrap-around next";

        cmd-shift-semicolon = "mode service";
      }
      // lib.listToAttrs (
        lib.concatMap (workspace: [
          (lib.nameValuePair "cmd-${workspace}" "workspace ${workspace}")
          (lib.nameValuePair "alt-shift-${workspace}" "move-node-to-workspace ${workspace}")
        ]) workspaces
      );

      mode.service.binding = {
        esc = [
          "reload-config"
          "mode main"
        ];
        # Reset the layout
        r = [
          "flatten-workspace-tree"
          "mode main"
        ];
        f = [
          "layout floating tiling"
          "mode main"
        ];
        backspace = [
          "close-all-windows-but-current"
          "mode main"
        ];

        cmd-shift-h = [
          "join-with left"
          "mode main"
        ];
        cmd-shift-j = [
          "join-with down"
          "mode main"
        ];
        cmd-shift-k = [
          "join-with up"
          "mode main"
        ];
        cmd-shift-l = [
          "join-with right"
          "mode main"
        ];
      };
    };
  };
}
