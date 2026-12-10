# Client only; system/tailscale.nix is the homelab-server variant. Switch tailnets with `tailscale switch`.
_: {
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--accept-routes"
    ];
  };
}
