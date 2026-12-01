# Options and defaults are in var.nix.
{
  var = {
    hostname = "d4080";
    username = "void";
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
