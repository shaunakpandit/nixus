{
  imports = [
    ./variables.nix
    ../../home/profiles/desktop.nix
    ../../home/discord.nix
    ../../home/helium.nix
    ../../home/joystickIdleInhibit.nix
    ../../home/games/prism.nix
    ../../home/mpv.nix
    ../../home/nightlight.nix
  ];

  home.stateVersion = "25.11";
}
