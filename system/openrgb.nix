# OpenRGB server for the case lighting; home/openrgb.nix paints it the theme's highlight.
{ config, pkgs, ... }:
{
  services.hardware.openrgb = {
    enable = true;
    # The NZXT driver sizes each channel from the devices it recognises, which is 0 LEDs for
    # non-NZXT fans, and rejects resizing; the patch allows it so Direct mode can reach them.
    package = pkgs.openrgb.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../packages/openrgb-nzxt-resizable-zones.patch ];
    });
  };

  home-manager.users.${config.var.username}.imports = [ ../home/openrgb.nix ];
}
