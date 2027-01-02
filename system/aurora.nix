# An Apple Silicon Mac running Aurora Linux (aurorasilicon.org), set up by the Aurora Installer.
# Aurora's overlay patches much of nixpkgs and its cache only covers its own pin, so flake.nix builds
# these hosts from Aurora's nixpkgs. Update with `aurora-update`; it refuses boot files an older generation can't use.
{
  config,
  lib,
  inputs,
  ...
}:
let
  inherit (inputs) aurora;
  inherit (aurora.inputs) apple-silicon;
in
{
  imports = [
    apple-silicon.nixosModules.default
    aurora.nixosModules.default
    aurora.nixosModules.image
    aurora.nixosModules.installed
  ];

  nixpkgs.overlays = [
    apple-silicon.overlays.default
    aurora.overlays.default
  ];

  aurora = {
    # mango is the desktop
    desktop = "minimal";
    update.flake = "${config.users.users.${config.var.username}.home}/dev/nixus#${config.var.hostname}";
  };

  # mango doesn't know about the camera notch, so keep the desktop below it; Aurora applies this at
  # boot. `f` only creates a missing file, so a later `aurora-control notch on` wins.
  systemd.tmpfiles.rules = [ "f /var/lib/aurora/control/notch 0644 root root - hidden" ];

  # Aurora turns the keyboard backlight off after 30 seconds without input; macOS keeps it on by default.
  # It still follows the light sensor.
  systemd.services.aurora-kbd-light.environment.AURORA_KBD_LIGHT_IDLE_SECONDS = "0";

  # Aurora's CPU power budget and profile hooks run only alongside this.
  services.power-profiles-daemon.enable = true;

  # Both override system/boot.nix. Apple's firmware has no EFI variables to write, and Aurora warns that
  # GRUB probing other disks can hang U-Boot; macOS is picked by holding the power button instead.
  boot.loader = {
    efi.canTouchEfiVariables = lib.mkForce false;
    grub.useOSProber = lib.mkOverride 40 false;
  };
}
