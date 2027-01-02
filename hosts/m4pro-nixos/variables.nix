# Options and defaults are in var.nix.
{
  var = {
    hostname = "m4pro";
    username = "void";
    theme = "darkmetal-proton";
    font = "lilex";
    # No Alt/Super swap as on t14: Command already sits beside the space bar.
    remap = "caps:ctrl_modifier";
    suspendOnBatteryOnly = true;
    monitors.eDP-1 = {
      mode = "fill";
      # 2240x1400; divides the 3024x1890 below the notch exactly.
      scale = 1.35;
    };
  };
}
