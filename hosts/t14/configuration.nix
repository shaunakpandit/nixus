{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./variables.nix
    ./hardware-configuration.nix
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad-t14-amd-gen2
    ../../system/profiles/desktop.nix
    ../../system/laptop.nix
    ../../system/cachyos.nix
    ../../system/gaming
    ../../system/protondrive.nix
    ../../system/thothBuilder.nix
    ../../system/openrouter.nix
    ../../system/tailscaleClient.nix
  ];

  # TODO: set as 'pkgs.linuxPackages_latest;' on first build
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest;

  environment.systemPackages = [ pkgs.compose2nix ];

  system.stateVersion = "25.11"; # Release of the first install; never change it.
}
