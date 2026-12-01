# Options and defaults are in var.nix.
{
  var = {
    hostname = "t14";
    username = "void";
    theme = "techbase-lite";
    font = "zed-mono";
    remap = "caps:ctrl_modifier,altwin:swap_lalt_lwin";
    suspendOnBatteryOnly = true;
    monitors.eDP-1.mode = "stretch";
  };
}
