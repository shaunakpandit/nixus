# Personal laptops running mango. Pair with home/profiles/laptop.nix.
{ pkgs, ... }:
{
  imports = [
    ./desktop.nix
    ../openrouter.nix
    ../protondrive.nix
    ../ramaShares.nix
  ];

  # Client only; system/tailscale.nix is the homelab-server variant. Switch tailnets with `tailscale switch`.
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--accept-routes"
    ];
  };

  environment.systemPackages = [ pkgs.compose2nix ];
}
