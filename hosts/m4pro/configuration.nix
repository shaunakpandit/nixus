# Personal MacBook Pro (nix-darwin), mainly for Go. First switch: README.md, "macOS".
{ config, ... }:
let
  home = config.users.users.${config.var.username}.home;
in
{
  imports = [
    ./variables.nix
    ../../system/profiles/mac.nix
    ../../system/darwin/docker.nix
    ../../system/darwin/mysql.nix
    ../../system/gaming/runelite.nix
  ];

  # After Finder, which macOS always puts first. Home Manager Apps are home-manager's copies of nixpkgs apps.
  system.defaults.dock.persistent-apps = [
    "${home}/Applications/Home Manager Apps/Ghostty.app"
    "${home}/Applications/Home Manager Apps/LibreWolf.app"
    "${home}/Applications/Home Manager Apps/Zed.app"
    "/Applications/Plexamp.app"
  ];

  system.stateVersion = 6;
}
