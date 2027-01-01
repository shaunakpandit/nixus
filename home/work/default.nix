# Work tools. Teams, OneDrive (SharePoint) and Docker Desktop are casks in system/darwin/.
{ pkgs, ... }:
{
  imports = [
    ./dev.nix
    ./aliases.nix
    ./pickers.nix
    ./theaShare.nix
    ./workspace.nix
  ];

  home.packages = with pkgs; [
    _1password-cli
    awscli2
    backblaze-b2
    # Database GUI for MySQL and PostgreSQL; enable its Vim keymap in settings
    beekeeper-studio
    caddy
    powershell
  ];

  programs.aerospace.settings.mode.main.binding.cmd-shift-t =
    "exec-and-forget open -n \"/Applications/Microsoft Teams.app\"";

  programs.git = {
    lfs.enable = true;
    settings = {
      user.email = "shaunak@thea.study";
      push.autoSetupRemote = true;
    };
  };
}
