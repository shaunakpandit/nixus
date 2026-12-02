{
  imports = [
    ./variables.nix
    ../../home/profiles/work.nix
    ../../home/mango/dashboard.nix
    ../../home/nightlight.nix
  ];

  home.stateVersion = "25.11";
}
