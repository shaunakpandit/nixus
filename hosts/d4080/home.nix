{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./variables.nix
    ../../home/profiles/desktop.nix
    ../../home/vimma.nix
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
  wayland.windowManager.mango.settings = {
    # translucent and blurred windows flicker on the AW3225QF at 240 Hz (NVIDIA)
    focused_opacity = 1.0;
    unfocused_opacity = 1.0;
    blur = 0;
    blur_layer = 0;
    # clichat as a tall narrow window: sizes <= 1 are fractions of the monitor; no offsets means centered.
    # A smaller font than the 12pt default, so the chat keeps its layout in the narrow window.
    window_rule = [ "is_named_scratchpad:1,width:0.16,height:0.47,title:clichat-scratch" ];
    bind = [
      "SUPER+SHIFT,s,toggle_named_scratchpad,none,clichat-scratch,ghostty --title=clichat-scratch --font-size=10 -e ${config.home.homeDirectory}/dev/clichat/clichat"
    ];
  };

  home.stateVersion = "25.11";
}
