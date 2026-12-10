# 2019 16" MacBook Pro (MacBookPro16,1, T2 chip): the t14's replacement.
{
  lib,
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./variables.nix
    ./hardware-configuration.nix
    # The T2 chip fronts the keyboard, trackpad, Touch Bar and audio, which only its linux-t2 kernel
    # drives; that kernel replaces the CachyOS one the t14 runs.
    inputs.nixos-hardware.nixosModules.apple-t2
    ../../system/profiles/desktop.nix
    ../../system/laptop.nix
    ../../system/gaming
    ../../system/protondrive.nix
    ../../system/thothBuilder.nix
    ../../system/openrouter.nix
    ../../system/tailscaleClient.nix
  ];

  # GRUB at the removable path (EFI/BOOT/BOOTX64.EFI), which the Mac firmware always finds,
  # so installs never write the T2's NVRAM boot entries.
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.grub.efiInstallAsRemovable = true;

  hardware.apple-t2 = {
    # Wi-Fi firmware, extracted at build time from Apple's macOS recovery image (no macOS on the disk).
    firmware.enable = true;
    # Intel drives the panel; the AMD dGPU renders only what runs with DRI_PRIME=1.
    enableIGPU = true;
  };

  # The dGPU never powers down on its own (~20 W idle against ~9 W off, per t2linux), and vga_switcheroo
  # can only turn it off at boot. Runs before logins so mango never opens it.
  systemd.services.amdgpu-off = {
    description = "Power off the AMD dGPU";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    before = [ "systemd-user-sessions.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      for _ in $(seq 30); do [ -e /sys/kernel/debug/vgaswitcheroo/switch ] && break; sleep 1; done
      echo OFF > /sys/kernel/debug/vgaswitcheroo/switch
    '';
  };
  # Boot entry "dgpu" keeps the dGPU on, for DRI_PRIME=1 games and the USB-C display outputs.
  specialisation.dgpu.configuration.systemd.services.amdgpu-off.enable = lib.mkForce false;

  environment.systemPackages = [ pkgs.compose2nix ];

  system.stateVersion = "26.11"; # Release of the first install; never change it.
}
