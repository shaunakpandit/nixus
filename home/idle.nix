{
  config,
  pkgs,
  lib,
  ...
}:
let
  wlopm = lib.getExe pkgs.wlopm;
  # home/idleSuspend.nix's sleep timer runs only while the screens are off, so every path that turns
  # them on stops it.
  timer =
    verb:
    lib.optionalString (
      config.var.sleepAfterScreenOff != null
    ) "; ${pkgs.systemd}/bin/systemctl --user ${verb} idle-sleep.timer";
in
{
  # Idle inhibitors (e.g. video playback in the browser) pause these timers.
  services.swayidle = {
    enable = true;
    timeouts = [
      {
        timeout = 300;
        command = "${wlopm} --off '*'" + timer "restart";
        resumeCommand = "${wlopm} --on '*'" + timer "stop";
      }
    ];
    events.after-resume = "${wlopm} --on '*'" + timer "stop";
  };
}
