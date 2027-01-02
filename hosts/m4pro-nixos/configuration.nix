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
  # Steam's runtime needs GTK 2, so its removal notice isn't ours to act on.
  nixpkgs.config.problems.handlers."gtk+".broken = "ignore";

  # Aurora enables sshd but makes its host keys only when it first starts, so sops can't read them.
  # system/sops.nix's age key does the decrypting.
  sops.age.sshKeyPaths = [ ];
  sops.gnupg.sshKeyPaths = [ ];

  environment.systemPackages = [ pkgs.mangohud ];
}
