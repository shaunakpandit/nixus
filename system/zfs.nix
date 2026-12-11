# ZFS for data pools (root stays on its own filesystem). The host sets
# networking.hostId and mounts its datasets; pool creation is a one-time
# `zpool create` documented in that host's configuration.nix.
{ pkgs, ... }:
{
  boot.supportedFilesystems = [ "zfs" ];
  boot.zfs.forceImportRoot = false;

  # The ZFS kernel module lags mainline and is marked broken on linuxPackages_latest.
  # A host setting its own kernel conflicts here on purpose; pick one ZFS supports.
  boot.kernelPackages = pkgs.linuxPackages;

  services.zfs.autoScrub.enable = true;

  # Opt-in per dataset: `zfs set com.sun:auto-snapshot=true <dataset>`.
  services.zfs.autoSnapshot = {
    enable = true;
    flags = "-k -p --utc";
  };
}
