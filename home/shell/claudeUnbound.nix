# Claude Code that never asks: every permission granted, no sandbox. Only claudeCodeHost.nix's denies
# (history rewrites, force pushes, rm, sudo, activation) and the escalations below are refused.
{ lib, pkgs, ... }:
{
  imports = [ ./claudeCodeHost.nix ];

  # Headless browser, set up like claudebox: the skill ships with agent-browser,
  # and nixpkgs' chromium replaces the one agent-browser would download.
  home.packages = [
    pkgs.agent-browser
    pkgs.chromium
  ];
  home.sessionVariables.AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe pkgs.chromium;
  programs.claude-code.skills.agent-browser = "${pkgs.agent-browser}/skills/agent-browser";

  programs.claude-code.settings = {
    skipDangerousModePermissionPrompt = true;
    permissions = {
      defaultMode = "bypassPermissions";
      # Other ways to root, besides sudo.
      deny = [
        "Bash(su:*)"
        "Bash(doas:*)"
        "Bash(pkexec:*)"
        "Bash(run0:*)"
        "Bash(systemd-run:*)"
        "Bash(machinectl:*)"
      ];
    };
  };
}
