# Every macOS host (nix-darwin). The host sets var.username and var.hostname in its variables.nix
# (options in var.nix). Pair with home/profiles/mac.nix.
{ config, inputs, ... }:
{
  imports = [
    ../../var.nix
    inputs.stylix.darwinModules.stylix
    ../stylix.nix
    ../cli.nix
    ../darwin/homebrew.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  nix.gc = {
    automatic = true;
    interval = {
      Weekday = 0;
      Hour = 3;
    };
    options = "--delete-older-than 7d";
  };
  # In place of auto-optimise-store, which nix-darwin warns can corrupt the store on macOS.
  nix.optimise.automatic = true;

  # Owns homebrew and `system.defaults`; activation itself runs as root.
  system.primaryUser = config.var.username;
  users.users.${config.var.username}.home = "/Users/${config.var.username}";

  programs.zsh.enable = true;
  environment.pathsToLink = [ "/share/zsh" ];

  # tailscale-app is the standalone app (a system extension macOS network settings see), not
  # nix-darwin's services.tailscale, a CLI-only tailscaled that System Settings never recognizes.
  homebrew.casks = [
    "tailscale-app"
    # nixpkgs builds Plexamp for x86_64-linux only.
    "plexamp"
    # The Rex app; its CLI and settings are in home/rex.nix.
    "rex-app"
  ];
}
