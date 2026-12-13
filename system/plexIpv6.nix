# Plex over the tailnet's IPv6 address, for Plexamp on iPhone over T-Mobile cellular.
# That network is IPv6-only, and iOS turns 100.x addresses into NAT64 IPv6 ones that skip
# the tunnel, so Plexamp falls back to the slow Plex Relay. An IPv6 address isn't rewritten,
# but Plex 1.43 never listens on IPv6, so this forwards to it.
# In Plex > Settings > Network, set Custom server access URLs to http://[<tailscale ip -6>]:32500.
# Plex sees these clients as 127.0.0.1; `range` keeps them to tailnet devices.
{ pkgs, ... }:
let
  port = 32500;
in
{
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ port ];

  systemd.services.plex-ipv6 = {
    description = "Forward Plex to the tailnet over IPv6";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.socat}/bin/socat TCP6-LISTEN:${toString port},ipv6only=1,reuseaddr,fork,range=[fd7a:115c:a1e0::]/48 TCP4:127.0.0.1:32400";
      DynamicUser = true;
      Restart = "always";
    };
  };
}
