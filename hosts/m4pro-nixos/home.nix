{ lib, ... }:
{
  imports = [
    ./variables.nix
    ../../home/profiles/laptop.nix
  ];

  # The 3024px panel at t14's logical width of 1920, so the dashboard and scratchpads fit the same.
  # First, because mango applies only the first matching rule.
  wayland.windowManager.mango.settings.monitor_rule = lib.mkBefore [ "name:eDP-1, scale:1.575" ];

  home.stateVersion = "26.05";
}
