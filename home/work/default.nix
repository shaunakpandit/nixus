# Work tools. Teams, OneDrive (SharePoint) and Docker Desktop are casks in system/darwin/.
{ pkgs, ... }:
{
  imports = [ ./dev.nix ];

  home.packages = with pkgs; [
    _1password-cli
    awscli2
    caddy
    powershell
  ];

  programs.git = {
    lfs.enable = true;
    settings = {
      user.email = "shaunak@thea.study";
      push.autoSetupRemote = true;
    };
  };
}
