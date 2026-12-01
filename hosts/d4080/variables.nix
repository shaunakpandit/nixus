# Options and defaults are in var.nix.
{
  var = {
    hostname = "d4080";
    username = "void";
    theme = "black-metal-immortal";
    font = "zed-mono";
    idleSleep = "suspend-then-hibernate";
    monitors = {
      DP-4 = {
        wallpaper = "wide";
        mode = "fit";
      };
      DP-6.wallpaper = "wide";
    };
  };
}
