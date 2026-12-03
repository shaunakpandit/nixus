# Paints the NZXT B650E's fan channels and the GPU (system/openrgb.nix) the highlight, base0B, of
# the dark theme in var.theme's pair (themes/pairs.nix), so the bar's theme toggle leaves it alone.
{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  pairs = import ../themes/pairs.nix;
  dark = lib.findFirst (
    theme: theme == config.var.theme || pairs.${theme} == config.var.theme
  ) config.var.theme (lib.attrNames pairs);
  channels = map (channel: lib.toInt osConfig.lib.themes.${dark}.palette."base0B-rgb-${channel}") [
    "r"
    "g"
    "b"
  ];
  lowest = lib.foldl' lib.min 255 channels;
  spread = lib.foldl' lib.max 0 channels - lowest;
  # The hue at full saturation and brightness: LEDs wash out pastels and show dark colors as dim.
  color =
    if spread == 0 then
      "FFFFFF"
    else
      lib.concatMapStrings (
        value: lib.fixedWidthString 2 "0" (lib.toHexString ((value - lowest) * 255 / spread))
      ) channels;

  # Through the server, not the openrgb CLI: the CLI drops to its own device scan when the server
  # handshake is slow, and there a resize never sticks. Fails until the server is up and has found
  # the board, so the unit retries.
  paint =
    pkgs.writers.writePython3 "openrgb-color" { libraries = [ pkgs.python3Packages.openrgb-python ]; }
      ''
        from openrgb import OpenRGBClient
        from openrgb.utils import DeviceType, RGBColor

        color = RGBColor.fromHEX("${color}")


        def board(client):
            return next(d for d in client.devices if "NZXT B650E" in d.name)


        client = OpenRGBClient()
        # Every channel at the driver's maximum; LEDs past a chain's end are ignored.
        for zone in board(client).zones:
            zone.resize(40)
        client.update()
        device = board(client)
        device.set_mode("direct")
        device.set_color(color)
        for gpu in (d for d in client.devices if d.type == DeviceType.GPU):
            gpu.set_mode("static")
            gpu.set_color(color)
      '';
in
{
  systemd.user.services.openrgb-color = {
    Unit.Description = "Set the fan and GPU lighting to the theme's highlight";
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
