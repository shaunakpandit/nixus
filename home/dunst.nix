# Notification daemon; colors and font come from stylix
{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.dunst.enable = true;
  # Stylix frames normal notifications in base0D, which limited-palette themes keep gray; use the
  # theme's highlight instead.
  services.dunst.settings.urgency_normal = lib.mapAttrs (_: lib.mkForce) {
    frame_color = "#${config.lib.stylix.colors.base0B}";
    highlight = "#${config.lib.stylix.colors.base0B}";
  };

  # cliamp's notify API looks up notify-send on PATH
  home.packages = [ pkgs.libnotify ];

  # A bell in any tmux window becomes a notification.
  programs.tmux.extraConfig = ''
    set-hook -g alert-bell 'run-shell -b "${lib.getExe' pkgs.libnotify "notify-send"} -a tmux #{q:session_name}:#{q:window_name} #{q:pane_title}"'
  '';

  # Ring the bell (not Ghostty's escape, which tmux swallows) on permission and input prompts
  programs.claude-code.settings.preferredNotifChannel = "terminal_bell";
}
