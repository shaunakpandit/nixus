# Linux desktop on mango. Pair with system/profiles/desktop.nix.
{
  imports = [
    ./base.nix
    ../mango
    ../ghostty.nix
    ../librewolf.nix
    ../claudebrowser.nix
    ../mangobar.nix
    ../themeToggle.nix
    ../fuzzel.nix
    ../dunst.nix
    ../capture.nix
    ../feh.nix
    ../sioyek.nix
    ../easyeffects.nix
    ../iptvnator.nix
    ../idleSuspend.nix
    ../shell/newsboat.nix
    ../shell/claudeCode.nix
  ];
}
