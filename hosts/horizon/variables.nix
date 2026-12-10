# Options and defaults are in var.nix.
{
  var = {
    hostname = "horizon";
    username = "void";
    theme = "darkmetal-proton";
    font = "lilex";
    # Cmd (Super) already sits next to the space bar on a Mac, so no alt/win swap as on the t14.
    remap = "caps:ctrl_modifier";
    suspendOnBatteryOnly = true;
    monitors.eDP-1.mode = "fill";
  };
}
