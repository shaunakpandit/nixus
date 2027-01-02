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
      # 1805x1128 below the notch, closest to macOS's "More Space" (1800x1125). Not its exact 1.68:
      # clients get the scale in 1/120 steps, and anything between them blurs text.
      scale = 1.675;
    };
  };
}
