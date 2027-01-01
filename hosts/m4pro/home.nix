{ lib, ... }:
{
  imports = [
    ./variables.nix
    ../../home/profiles/mac.nix
    ../../home/librewolf.nix
    ../../home/go.nix
    ../../home/games/prism.nix
  ];

  # On the personal tailnet itself, so Rex reaches each server by name (thea needs home/personalTailnet.nix).
  programs.rex.config = lib.concatMapStrings (name: ''
    rex.host{ label = "${name}", endpoints = { "http://${name}:7297" } }
  '') (import ../../home/rexServers.nix);

  home.stateVersion = "27.05";
}
