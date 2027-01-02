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
    ../../home/claudebrowser.nix
    ../../home/discord.nix
    ../../home/dolphin.nix
    ../../home/helium.nix
    ../../home/joystickIdleInhibit.nix
    ../../home/games/prism.nix
    ../../home/mpv.nix
    ../../home/nightlight.nix
  ];

  # The AW3225QF is the main monitor. Wayland has no primary output, so mango focuses it at login
  # (new windows and notifications open there) and XWayland marks it RandR primary, which
  # Wine/Proton and X11 games use. Xwayland stays up for the session (xwayland_persistence).
  # NVIDIA renumbers the DP ports between boots, so match the model and look the port up at login.
  services.dunst.settings.global.follow = "keyboard";
  wayland.windowManager.mango.autostart_sh = ''
    ${lib.getExe pkgs.xrandr} --primary --output "$(${lib.getExe pkgs.wlr-randr} --json | ${lib.getExe pkgs.jq} -r '.[] | select(.model == "AW3225QF") | .name')"
    mmsg dispatch focusmon,model:AW3225QF
  '';
  wayland.windowManager.mango.settings = {
    # clichat as a tall narrow window: sizes <= 1 are fractions of the monitor; no offsets means centered.
    # A smaller font than the 12pt default, so the chat keeps its layout in the narrow window.
    window_rule = [ "is_named_scratchpad:1,width:0.16,height:0.47,title:clichat-scratch" ];
    bindn = [
      "SUPER+SHIFT,s,toggle_named_scratchpad,none,clichat-scratch,ghostty --title=clichat-scratch --font-size=10 -e ${config.home.homeDirectory}/dev/clichat/clichat"
    ];
  };

  home.stateVersion = "25.11";
}
