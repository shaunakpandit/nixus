# Options and defaults are in var.nix.
{
  var = {
    hostname = "d4080";
    username = "void";
    theme = "darkmetal-proton";
    font = "lilex";
    idleScreenOff = false;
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
    # DP-4, the AW3225QF, takes the theme's main (horizontal) wallpaper; DP-6 is the rotated 27GN950.
    monitors.DP-6.wallpaper = "vertical";
  };
}
