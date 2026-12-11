# Rex server for var.username, reached from the Rex Mac and iOS apps at http://<host>:7297 through the host's own tailscale.
# Only the tailnet node's owner may connect (the tagged claudebox VM sets this up separately in system/claudebox.nix).
{ config, ... }:
{
  # The server is a home-manager user service; linger starts it at boot and keeps its sessions across logouts.
  users.users.${config.var.username}.linger = true;
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 7297 ];

  home-manager.users.${config.var.username} = {
    imports = [ ../home/rex.nix ];
    services.rex = {
      enable = true;
      extraListen = [ "tailnet://:7297" ];
    };
  };
}
