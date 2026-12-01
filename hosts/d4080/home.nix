{ lib, pkgs, ... }:
{
  imports = [
    ./variables.nix
    ../../home/profiles/desktop.nix
    ../../home/discord.nix
    ../../home/dolphin.nix
    ../../home/helium.nix
    ../../home/joystickIdleInhibit.nix
    ../../home/games/prism.nix
    ../../home/mpv.nix
    ../../home/nightlight.nix
  ];

  # The AW3225QF (DP-4) is the main monitor. Wayland has no primary output, so: dunst pins to it,
  # mango focuses it at login so new windows open there, and XWayland marks it RandR primary,
  # which Wine/Proton and X11 games use. Xwayland stays up for the session (xwayland_persistence).
  services.dunst.settings.global.monitor = "DP-4";
  wayland.windowManager.mango.autostart_sh = ''
    ${lib.getExe pkgs.xrandr} --output DP-4 --primary
    mmsg dispatch focusmon,DP-4
  '';

  home.stateVersion = "25.11";
}
