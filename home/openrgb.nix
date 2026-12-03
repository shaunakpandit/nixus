# Paints the NZXT B650E's fan channels (system/openrgb.nix) the theme's highlight, base0B. A home
# unit, so the theme toggle's specialisation (home/themeToggle.nix) carries its own color and
# activation restarts it.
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

  # Through the server, not the openrgb CLI: the CLI drops to its own device scan when the server
  # handshake is slow, and there a resize never sticks. Fails until the server is up and has found
  # the board, so the unit retries.
  paint =
    pkgs.writers.writePython3 "openrgb-color" { libraries = [ pkgs.python3Packages.openrgb-python ]; }
      ''
        from openrgb import OpenRGBClient
        from openrgb.utils import RGBColor


        def board(client):
            return next(d for d in client.devices if "NZXT B650E" in d.name)


        client = OpenRGBClient()
        # Every channel at the driver's maximum; LEDs past a chain's end are ignored.
        for zone in board(client).zones:
            zone.resize(40)
        client.update()
        device = board(client)
        device.set_mode("direct")
        device.set_color(RGBColor.fromHEX("${color}"))
      '';
in
{
  systemd.user.services.openrgb-color = {
    Unit.Description = "Set the fan lighting to the theme's highlight";
    Service = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = paint;
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
