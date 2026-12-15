# Options and defaults are in var.nix.
{
  var = {
    hostname = "d4080";
    username = "void";
    theme = "darkmetal-proton";
    font = "lilex";
    # Screens off after 5 idle minutes or on SUPER+ALT+h for a fast return; hibernate 2h after that.
    sleepAfterScreenOff = "2h";
    # BIOS 1.12 (2022-11) offers no S3: suspend is s2idle without firmware support, the path where
    # resume hung the NVIDIA display. TODO: update the BIOS (NZXT N7 B650E downloads page, then set
    # S3 Auto, ErP off, PCIe devices power on again); if /sys/power/mem_sleep then shows [deep],
    # go back to "suspend-then-hibernate".
    idleSleep = "hibernate";
    # Translucent and blurred windows flicker on the AW3225QF at 240 Hz (NVIDIA); opaque turns blur off.
    opacity = {
      focused = 1;
      unfocused = 1;
      bar = 1;
    };
    # The rotated 27GN950 takes the vertical wallpaper; the AW3225QF gets main. Keyed by swaybg's
    # "make model serial": NVIDIA renumbers the DP ports between boots.
    monitors."LG Electronics 27GN950 010NTQDFT620".wallpaper = "vertical";
  };
}
