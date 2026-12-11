{ config, inputs, ... }:
let
  enabled = {
    enable = true;
    openFirewall = true;
  };

  # qBittorrent's own WebUI inside the VPN namespace; nixarr whitelists the bridge subnet, so no password.
  qbittorrent = category: {
    name = "qBittorrent";
    implementation = "QBittorrent";
    fields = {
      host = config.vpnNamespaces.wg.namespaceAddress;
      port = config.nixarr.qbittorrent.qui.internalPort;
    }
    // category;
  };

  # settings-sync talks to the arr APIs over localhost.
  localAuth.settings.auth.required = "DisabledForLocalAddresses";
in
{
  imports = [
    inputs.nixarr.nixosModules.default
    ./nixarrSync.nix
  ];

  # wg.conf holds the WireGuard private key; a plain `cp` left it world-readable.
  systemd.tmpfiles.rules = [
    "d ${dirOf config.nixarr.vpn.wgConf} 0700 root root -"
    "z ${config.nixarr.vpn.wgConf} 0600 root root -"
  ]
  # Separate Plex music libraries. Setgid keeps new files in group media, like nixarr's own library dirs.
  ++ map (format: "d ${config.nixarr.mediaDir}/library/music/${format} 2775 root media -") [
    "flacs"
    "mp3s"
  ];

  services.prowlarr = localAuth;
  services.sonarr = localAuth;
  services.radarr = localAuth;
  services.lidarr = localAuth;

  nixarr = {
    enable = true;
    mediaUsers = [ config.var.username ];

    # Proton WireGuard config, kept outside the repo (tmpfiles below keeps it root-only). One-time setup:
    #   sudo cp <proton-pt.conf> /data/.secret/wg.conf && sudo systemctl restart wg.service
    # Verify the namespace exits through Proton: sudo ip netns exec wg curl -s ifconfig.me
    vpn = {
      enable = true;
      wgConf = "/data/.secret/wg.conf";
    };

    # Only the torrent client goes through the VPN; the arrs get rate-limited by indexers behind it.
    # nixarrSync.nix creates the qui WebUI's (:5252) account and its qBittorrent connection.
    qbittorrent = enabled // {
      vpn.enable = true;
    };

    # LAN and tailnet. Keep Plex "Remote Access" off in its settings so it isn't exposed to the internet.
    plex = enabled;

    # Public trackers only. List available names: sudo nixarr show-prowlarr-schemas indexer | jq '.[].sort_name'
    # Pirate Bay and LimeTorrents return nothing in Radarr's movie categories, so Prowlarr never syncs
    # them there; Knaben (a search aggregator) is Radarr's real source, as YTS is always rejected as LQ.
    prowlarr = enabled // {
      settings-sync = {
        enable-nixarr-apps = true;
        indexers = map (sort_name: { inherit sort_name; }) [
          "pirate bay"
          "yts"
          "nyaa si"
          "limetorrents"
          "knaben"
        ];
      };
    };

    sonarr = enabled // {
      settings-sync.downloadClients = [ (qbittorrent { tvCategory = "sonarr"; }) ];
    };
    radarr = enabled // {
      settings-sync.downloadClients = [ (qbittorrent { movieCategory = "radarr"; }) ];
    };

    # Lidarr's download client and root folders are in nixarrSync.nix: nixarr has no settings-sync for it.
    lidarr = enabled;

    # Not nixarr's bazarr settings-sync: it never actually links Sonarr/Radarr (see nixarrSync.nix).
    bazarr = enabled;

    # One-time: sign in with Plex at :5055. nixarrSync.nix then adds Sonarr and Radarr.
    seerr = enabled;

    # TRaSH guide profiles. Sonarr: 2160p preferred, 1080p fallback. Radarr: 2160p only.
    recyclarr = {
      enable = true;
      configuration = {
        sonarr.series = {
          base_url = "http://localhost:8989";
          api_key = "!env_var SONARR_API_KEY";
          quality_definition.type = "series";
          quality_profiles = [
            {
              trash_id = "c4cadd6b35b95f62c3d47a408e53e2f7"; # WEB-2160p (Combined)
              reset_unmatched_scores.enabled = true;
            }
          ];
        };
        radarr.movies = {
          base_url = "http://localhost:7878";
          api_key = "!env_var RADARR_API_KEY";
          quality_definition.type = "movie";
          quality_profiles = [
            {
              trash_id = "64fb5f9858489bdac2af690e27c8f42f"; # UHD Bluray + WEB
              reset_unmatched_scores.enabled = true;
            }
          ];
        };
      };
    };
  };
}
