# The Linux side of the personal MacBook Pro (14", M4 Pro); hosts/m4pro is its macOS side.
{ pkgs, ... }:
{
  imports = [
    ./variables.nix
    ./hardware-configuration.nix
    ../../system/profiles/laptop.nix
    ../../system/aurora.nix
    ../../system/gaming/runelite.nix
  ];

  # Aurora's ARM Steam. system/gaming has the x86 one, with AMD and 32-bit drivers.
  programs.steam.enable = true;
  programs.gamemode.enable = true;

  environment.systemPackages = [ pkgs.mangohud ];
}
