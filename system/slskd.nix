# Soulseek for Lidarr: slskd inside nixarr's WireGuard namespace (the same Proton tunnel as qBittorrent), sharing
# nothing. Lidarr searches and grabs through the Tubifarry plugin; nixarrSync.nix adds its indexer and download client.
#
# One-time, a root-only env file outside the repo. The Soulseek account is registered on first login (any unused name);
# the web login is the nixarr one; the API key is what Lidarr uses (tr -dc a-f0-9 </dev/urandom | head -c 48):
#   sudo install -m 600 /dev/stdin /data/.secret/slskd.env <<< $'SLSKD_SLSK_USERNAME=...\nSLSKD_SLSK_PASSWORD=...\nSLSKD_USERNAME=...\nSLSKD_PASSWORD=...\nSLSKD_API_KEY=...'
{
  config,
  pkgs,
  ...
}:
let
  downloads = "${config.nixarr.mediaDir}/soulseek";
  inherit (config.services.slskd.settings) web soulseek;

  # The net8.0 build, matching nixpkgs' Lidarr runtime. Lidarr loads plugins from plugins/<owner>/<repo>.
  tubifarry = pkgs.fetchzip {
    url = "https://github.com/TypNull/Tubifarry/releases/download/v2.4.0/Tubifarry-v2.4.0.net8.0.zip";
    hash = "sha256-x/oRAfrCb++mS3kbIe/eRzgHRIk43U9taoxQykL5aJ8=";
    stripRoot = false;
  };
in
{
  services.slskd = {
    enable = true;
    group = "media";
    environmentFile = "/data/.secret/slskd.env";
    settings = {
      directories = {
        downloads = "${downloads}/downloads";
        incomplete = "${downloads}/incomplete";
      };
      shares.directories = [ ];
    };
  };

  systemd = {
    # Group-writable, so Lidarr (group media) can move imports out and clean up.
    services.slskd = {
      serviceConfig.UMask = "0002";
      vpnConfinement = {
        enable = true;
        vpnNamespace = "wg";
      };
    };

    # Read-only, so Tubifarry's self-updater can't replace the pinned release; a new pin restarts Lidarr.
    services.lidarr.serviceConfig.BindReadOnlyPaths = [
      "${tubifarry}:${config.nixarr.lidarr.stateDir}/plugins/TypNull/Tubifarry"
    ];

    tmpfiles.rules = [
      "z /data/.secret/slskd.env 0600 root root -"
    ]
    ++ map (dir: "d ${dir} 2775 slskd media -") [
      downloads
      "${downloads}/downloads"
      "${downloads}/incomplete"
    ];
  };

  # The web UI and API, for Lidarr on the bridge and the LAN; the listen port through the tunnel, like qBittorrent's.
  vpnNamespaces.wg = {
    portMappings = [
      {
        from = web.port;
        to = web.port;
      }
    ];
    openVPNPorts = [
      {
        port = soulseek.listen_port;
        protocol = "tcp";
      }
    ];
  };
  networking.firewall.allowedTCPPorts = [ web.port ];
}
