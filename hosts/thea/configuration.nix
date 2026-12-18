# Work MacBook Pro (nix-darwin). First switch: README.md, "macOS".
{ config, ... }:
let
  home = config.users.users.${config.var.username}.home;
in
{
  imports = [
    ./variables.nix
    ../../system/profiles/mac.nix
    ../../system/darwin/microsoft365.nix
    ../../system/darwin/docker.nix
    ../../system/darwin/mysql.nix
    ../../system/darwin/postgresql.nix
    ../../system/darwin/redis.nix
  ];

  # nixpkgs builds Plexamp for x86_64-linux only.
  homebrew.casks = [ "plexamp" ];

  # After Finder, which macOS always puts first. Home Manager Apps are home-manager's copies of nixpkgs apps.
  system.defaults.dock.persistent-apps = [
    "${home}/Applications/Home Manager Apps/Ghostty.app"
    "/Applications/Microsoft Teams.app"
    "/Applications/Discord.app"
    "/Applications/GitHub Desktop.app"
    "${home}/Applications/Home Manager Apps/Beekeeper Studio.app"
    "${home}/Applications/Home Manager Apps/Zed.app"
    "/Applications/Zen.app"
  ];

  system.stateVersion = 6;
}
