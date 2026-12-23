{ config, ... }:
let
  # nofail: a dead disk must not keep DNS (pihole) from booting. nofail also drops the
  # ordering before local-fs.target, so restore it: tmpfiles and services see the dataset, not the empty dir.
  dataset = device: {
    inherit device;
    fsType = "zfs";
    options = [
      "zfsutil"
      "nofail"
      "x-systemd.before=local-fs.target"
    ];
  };
in
{
  imports = [
    ./variables.nix
    ./hardware-configuration.nix
    ../../system/profiles/server.nix
    ../../system/nvidiaLegacy.nix
    ../../system/rex.nix
    ../../system/zfs.nix
    ../../system/nixarr.nix
    ../../system/slskd.nix
    ../../system/plexIpv6.nix
    ../../system/nas.nix
    ../../system/shellSecrets.nix
    ../../containers/unbound.nix
    ../../containers/pihole.nix
    ../../containers/glance-remote.nix
    ../../containers/grimmory.nix
    ../../containers/learnharness.nix
  ];

  # Read every service's logs (nixarr, samba, zfs) without sudo.
  users.users.${config.var.username}.extraGroups = [ "systemd-journal" ];

  # ZFS refuses to import a pool last used by another hostId; from /etc/machine-id.
  networking.hostId = "fa16950e";

  # The 6TB HDD; the 500GB SSD (root) is not part of it. Created once with:
  #   zpool create -o ashift=12 -o autoexpand=on -O compression=lz4 -O atime=off \
  #     -O xattr=sa -O acltype=posixacl -O dnodesize=auto -O mountpoint=none \
  #     tank /dev/disk/by-id/ata-ST6000NM0115-1YZ110_ZAD26M5G
  #   zfs create -o recordsize=1M -o mountpoint=/data/media tank/media
  #   zfs set com.sun:auto-snapshot=false tank
  #   zfs create -o compression=zstd -o com.sun:auto-snapshot=true -o mountpoint=/data/documents tank/documents
  # Add redundancy later with `zpool attach tank ata-ST6000NM0115-1YZ110_ZAD26M5G <new disk>`.
  fileSystems."/data/media" = dataset "tank/media";
  fileSystems."/data/documents" = dataset "tank/documents";

  # DHCP hands out rama itself, so without a fallback docker can't resolve the
  # registry to pull pihole while pihole is down. Port 53 refuses when pihole
  # is stopped, so glibc moves straight on to 1.1.1.1.
  networking.networkmanager.insertNameservers = [
    "127.0.0.1"
    "1.1.1.1"
  ];

  # After thoth's 03:00 run, so thoth's pulls don't land while pihole is restarting.
  systemd.services.update-containers.startAt = "Tue *-*-* 03:15:00";

  # No firewall entries: system/virtualisation.nix opens every container's published ports
  # (on every interface, so tailscale0 too). See `nix eval --raw .#ports.rama`.

  system.stateVersion = "26.05"; # Release of the first install; never change it.
}
