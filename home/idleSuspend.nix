{
  config,
  pkgs,
  lib,
  ...
}:
let
  systemd = "${pkgs.systemd}/bin";
  # Laptops only suspend on battery so long-running jobs on AC aren't
  # interrupted. Desktops have no battery, and systemd-ac-power reports AC there.
  sleep =
    lib.optionalString config.var.suspendOnBatteryOnly "${systemd}/systemd-ac-power || "
    + "${systemd}/systemctl ${config.var.idleSleep}";
  delay = config.var.sleepAfterScreenOff;
in
{
  imports = [ ./idle.nix ];

  services.swayidle.timeouts = lib.optional (delay == null) {
    timeout = 900;
    command = sleep;
  };

  # Started when the screens go off and stopped when they come on (home/idle.nix).
  systemd.user = lib.mkIf (delay != null) {
    services.idle-sleep = {
      Unit.Description = "Sleep after the screens have been off for ${delay}";
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.runtimeShell} -c ${lib.escapeShellArg sleep}";
      };
    };
    timers.idle-sleep = {
      # Stopped with swayidle (crash, restart, logout), so it never outlives the resume that cancels it.
      Unit = {
        BindsTo = [ "swayidle.service" ];
        After = [ "swayidle.service" ];
      };
      Timer = {
        OnActiveSec = delay;
        # Inactive once fired, so the next screen-off starts it again.
        RemainAfterElapse = false;
      };
    };
  };
}
