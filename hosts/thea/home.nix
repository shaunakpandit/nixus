{
  imports = [
    ./variables.nix
    ../../home/profiles/mac.nix
    ../../home/work
    ../../home/zed.nix
    ../../home/rex.nix
    ../../home/personalTailnet.nix
  ];

  home.stateVersion = "25.11";
}
