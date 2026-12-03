# Sets every OpenRGB device (system/openrgb.nix) to the theme's highlight, base0B. A home unit, so
# the theme toggle's specialisation (home/themeToggle.nix) carries its own color and activation
# restarts it.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  channels = map (channel: lib.toInt config.lib.stylix.colors."base0B-rgb-${channel}") [
    "r"
    "g"
    "b"
  ];
  brightest = lib.foldl' lib.max 1 channels;
  # Scaled to full brightness: light themes' highlights are dark (lightmetal-proton's 140350), and
  # LEDs show a dark color as dim, not dark.
  color = lib.concatMapStrings (
    value: lib.fixedWidthString 2 "0" (lib.toHexString (value * 255 / brightest))
  ) channels;
in
{
  systemd.user.services.openrgb-color = {
    Unit.Description = "Set RGB lighting to the theme's highlight";
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe pkgs.openrgb} --mode static --color ${color}";
      # Fails with no devices while the server is still detecting them at boot.
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
