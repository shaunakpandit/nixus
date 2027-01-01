# Graphical machines running mango. Pair with home/profiles/desktop.nix.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./base.nix
    ../audio.nix
    ../cliamp.nix
    ../mango.nix
    ../peripherals.nix
    # Writes browser policies for users who import home/helium.nix; does nothing otherwise.
    inputs.helium.nixosModules.helium
  ];

  users.users.${config.var.username}.packages = [
    pkgs.kdePackages.dolphin
  ]
  # x86 only
  ++ lib.optional (lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.plexamp) pkgs.plexamp;

  environment.systemPackages = [ pkgs.wev ];
}
