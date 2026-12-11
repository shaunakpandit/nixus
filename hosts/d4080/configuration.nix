{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./variables.nix
    ./hardware-configuration.nix
    ../../system/profiles/desktop.nix
    ../../system/nvidia.nix
    ../../system/cachyos.nix
    ../../system/fail2ban.nix
    ../../system/gaming
    ../../system/gaming/performance.nix
    ../../system/gaming/starcitizen.nix
    ../../system/protondrive.nix
    ../../system/ramaShares.nix
    ../../system/openrgb.nix
  ];

  # what CachyOS installs on Zen 4: ThinLTO and -march=znver4.
  # The kernel is cached but the nvidia module for it builds locally
  boot.kernelPackages = pkgs.cachyosKernels.linuxPackages-cachyos-latest-lto-zen4;

  # How long suspend-then-hibernate stays suspended; unused while var.idleSleep is "hibernate".
  systemd.sleep.settings.Sleep.HibernateDelaySec = "15min";

  # Wake-on-LAN so `ssh d4080` can wake it (home/shell/shell.nix). Waking from hibernate also needs
  # the BIOS to allow PCIe wake with ErP off. networking.interfaces.<name>.wakeOnLan matches the
  # kernel's original name (eth0), not enp7s0, so it never applies; match the MAC instead.
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", ATTR{address}=="${config.var.homelab.d4080Mac}", RUN+="${lib.getExe pkgs.ethtool} -s $name wol g"
  '';

  users.users.${config.var.username}.extraGroups = [ "input" ];

  fonts.packages = with pkgs; [
    nerd-fonts.lilex
  ];

  system.stateVersion = "25.11"; # Release of the first install; never change it.
}
