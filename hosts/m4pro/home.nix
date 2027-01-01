{
  imports = [
    ./variables.nix
    ../../home/profiles/mac.nix
    ../../home/librewolf.nix
    ../../home/go.nix
    ../../home/rexHosts.nix
    ../../home/games/prism.nix
  ];

  home.stateVersion = "27.05";
}
