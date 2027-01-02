{
  imports = [
    ./variables.nix
    ../../home/profiles/laptop.nix
    ../../home/claudebrowser.nix
    ../../home/isle.nix
  ];

  home.stateVersion = "26.05";
}
