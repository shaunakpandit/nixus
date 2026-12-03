# Options and defaults are in var.nix.
{
  var = {
    hostname = "d4080";
    username = "void";
    theme = "darkmetal-proton";
    font = "lilex";
    idleScreenOff = false;
    idleSleep = "suspend-then-hibernate";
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
