# OpenRGB server for the case lighting; home/openrgb.nix paints it the theme's highlight.
{ config, ... }:
{
  services.hardware.openrgb.enable = true;

  home-manager.users.${config.var.username}.imports = [ ../home/openrgb.nix ];
}
