# Plex over the tailnet's IPv6 address, for Plexamp on iPhone over T-Mobile cellular.
# That network is IPv6-only, and iOS turns 100.x addresses into NAT64 IPv6 ones that skip
# the tunnel, so Plexamp falls back to the slow Plex Relay. An IPv6 address isn't rewritten,
# but Plex 1.43 never listens on IPv6, so this forwards to it.
# Plex sees these clients as 127.0.0.1; `range` keeps them to tailnet devices.
{ config, pkgs, ... }:
let
  port = 32500;
  plex = config.services.plex;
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

  # Plex keeps its settings in its own Preferences.xml, so set them through its local API on every start.
  # Only settings that differ are written, so reruns change nothing.
  systemd.services.plex-tailnet-settings = {
    description = "Set Plex's network settings for the tailnet";
    after = [
      "plex.service"
      "tailscaled.service"
    ];
    bindsTo = [ "plex.service" ];
    # Not RemainAfterExit, so every (re)start of Plex pulls this in again.
    wantedBy = [ "plex.service" ];
    path = [
      pkgs.curl
      pkgs.xmlstarlet
      config.services.tailscale.package
    ];
    serviceConfig = {
      Type = "oneshot";
      User = plex.user;
      TimeoutStartSec = "5min";
    };
    script = ''
      set -euo pipefail
      api=http://127.0.0.1:32400
      if ! token=$(xmlstarlet sel -t -v /Preferences/@PlexOnlineToken "${plex.dataDir}/Plex Media Server/Preferences.xml"); then
        echo "Plex isn't signed in yet; nothing to set" >&2
        exit 0
      fi
      until curl -fsS -o /dev/null $api/identity; do sleep 2; done
      until address=$(tailscale ip -6); do sleep 2; done

      declare -A wanted=(
        # Plexamp is told to reach Plex through the forwarder above, and on thea through its loopback forward
        # over the personal tailnet (home/personalTailnet.nix). Other devices find nothing on that port and use the rest.
        [customConnections]="http://[$address]:${toString port},http://127.0.0.1:32400"
        # Tailscale only: no traffic through Plex's servers.
        [RelayEnabled]=0
        # Other tailnet clients (reaching 100.x directly) stream as local.
        # Setting this drops Plex's default, the server's own subnet, so the home LAN is listed too.
        [LanNetworksBandwidth]="${config.var.homelab.lan},100.64.0.0/10,fd7a:115c:a1e0::/48"
      )
      current=$(curl -fsS -H "X-Plex-Token: $token" $api/:/prefs)
      for setting in "''${!wanted[@]}"; do
        # Plex reports booleans as true/false but is sent 1/0, as its web app does.
        value=$(xmlstarlet sel -t -v "//Setting[@id='$setting']/@value" <<< "$current" | sed 's/^true$/1/; s/^false$/0/' || true)
        if [ "$value" != "''${wanted[$setting]}" ]; then
          curl -fsS -X PUT -H "X-Plex-Token: $token" -G --data-urlencode "$setting=''${wanted[$setting]}" $api/:/prefs
          echo "set $setting=''${wanted[$setting]} (was '$value')"
        fi
      done
    '';
  };
}
