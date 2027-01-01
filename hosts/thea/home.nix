{
  imports = [
    ./variables.nix
    ../../home/profiles/mac.nix
    ../../home/work
    ../../home/zen.nix
    ../../home/personalTailnet.nix
  ];

  home.stateVersion = "25.11";
}
