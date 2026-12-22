{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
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

  # nixarr's sabnzbd-api service extracts this key; the sync services read it through the sabnzbd-api group.
  sabnzbd = category: {
    name = "SABnzbd";
    implementation = "Sabnzbd";
    fields = {
      host = "127.0.0.1";
      port = config.nixarr.sabnzbd.guiPort;
      apiKey.secret = "${config.nixarr.stateDir}/secrets/sabnzbd.api-key";
    }
    // category;
  };

  # Root-only secrets reach the services that run as their own users through systemd credentials.
  credential = unit: name: "/run/credentials/${unit}.service/${name}";
  indexerKeys = [
    "nzbgeek"
    "nzbfinder"
  ];

  # settings-sync talks to the arr APIs over localhost.
  localAuth.settings.auth.required = "DisabledForLocalAddresses";

  # Never media, and how malware rides in from public indexers: a "movie" that is setup.exe, a .lnk, a script, or a
  # disc image hiding one. Both qBittorrent and SABnzbd refuse these.
  blockedExtensions = [
    # Windows executables, installers, and shortcuts
    "exe"
    "com"
    "scr"
    "pif"
    "msi"
    "msp"
    "msc"
    "cpl"
    "dll"
    "sys"
    "lnk"
    "url"
    "scf"
    "inf"
    "hta"
    "chm"
    "gadget"
    "application"
    # Scripts
    "bat"
    "cmd"
    "ps1"
    "psm1"
    "vbs"
    "vbe"
    "js"
    "jse"
    "wsf"
    "wsh"
    "reg"
    "jar"
    "py"
    "pl"
    "sh"
    # Other platforms' executables and packages
    "apk"
    "app"
    "dmg"
    "pkg"
    "deb"
    "rpm"
    "run"
    "bin"
    "appimage"
    # Disc and VM images, which can carry any of the above (and the arrs can't import)
    "iso"
    "img"
    "vhd"
    "vhdx"
  ];

  # Custom formats of our own, which recyclarr syncs beside TRaSH's, each scored to reject.
  customFormat = name: specification: {
    trash_id = builtins.hashString "md5" name;
    inherit name;
    specifications = [
      (
        {
          inherit name;
          negate = false;
          required = false;
        }
        // specification
      )
    ];
  };
  # The arrs read a release's languages from its title: "iTA-ENG" parses as Italian + English, but "DUAL" and
  # "MULTi" parse as nothing, so each needs a format.
  languageFormats = [
    # Any language besides the original (-2): an English film's Italian or Portuguese dub track.
    (customFormat "Foreign Dub" {
      implementation = "LanguageSpecification";
      fields = {
        value = -2;
        exceptLanguage = true;
      };
    })
    (customFormat "Dual Audio" {
      implementation = "ReleaseTitleSpecification";
      fields.value = ''\b(dual|multi)\b(?![ ._-]?subs?)'';
    })
  ];
  ownFormats = {
    # Quality definitions cap size per minute; this caps a whole movie. Not Sonarr: season packs run larger.
    radarr = languageFormats ++ [
      (customFormat "Over 40 GB" {
        implementation = "SizeSpecification";
        fields = {
          min = 40;
          max = 10000;
        };
      })
    ];
    sonarr = languageFormats;
  };
  recyclarrSettings = pkgs.writeText "recyclarr-settings.yml" (
    builtins.toJSON {
      resource_providers = lib.mapAttrsToList (service: formats: {
        name = "nixus-${service}";
        type = "custom-formats";
        path = pkgs.linkFarm "recyclarr-${service}-formats" (
          map (format: {
            name = "${format.trash_id}.json";
            path = builtins.toFile "${format.trash_id}.json" (builtins.toJSON format);
          }) formats
        );
        inherit service;
      }) ownFormats;
    }
  );
  # English films in English only, foreign ones in their original language: reject a release missing the
  # original language (TRaSH's "Language: Not Original", whose id differs per app) or matching our formats.
  rejectedFormats = service: notOriginal: profile: [
    {
      trash_ids = [ notOriginal ] ++ map (format: format.trash_id) ownFormats.${service};
      assign_scores_to = [
        {
          name = profile;
          score = -10000;
        }
      ];
    }
  ];
in
{
  imports = [
    inputs.nixarr.nixosModules.default
    ./nixarrSync.nix
    ./dispatcharr.nix
    ./books.nix
    ./mediaStatus.nix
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
  ]
  # recyclarr reads resource providers only from settings.yml in its config dir, not from --config.
  ++ [ "L+ ${config.nixarr.recyclarr.stateDir}/settings.yml - - - - ${recyclarrSettings}" ];

  # SABnzbd's API key and Usenet logins, one-time: sudo install -m 600 /dev/stdin /data/.secret/usenet.ini.
  # Pinning api_key here means nixarr's sabnzbd-api never reads a not-yet-generated one. The servers themselves
  # are below; this file only adds each one's login, merged in by name. sabnzbd won't start until it exists.
  #   [misc]
  #   api_key = <output of: tr -dc a-f0-9 </dev/urandom | head -c 32>
  #   [servers]
  #   [[newshosting]]
  #   username = ...
  #   password = ...
  #   (and the same for frugal, frugal-bonus, blocknews)
  services = {
    prowlarr = localAuth;
    sonarr = localAuth;
    radarr = localAuth;
    lidarr = localAuth;
    sabnzbd = {
      secretFiles = [ (credential "sabnzbd" "usenet") ];
      settings = {
        # Abort (2) a job with a blocked file, even one inside a RAR, so the arrs blocklist it and grab another
        # release; pausing (1) would leave it stuck. Same for a passworded RAR, the usual "codec.exe" bait.
        misc = {
          unwanted_extensions = blockedExtensions;
          action_on_unwanted_extensions = 2;
          pause_on_pwrar = 2;
        };
        categories = lib.genAttrs [ "sonarr" "radarr" "lidarr" ] (name: {
          inherit name;
          dir = "${config.nixarr.mediaDir}/usenet/${name}";
        });
        # Lower priority is tried first; the rest only fill missing articles. Connections are each plan's limit.
        servers =
          lib.mapAttrs
            (
              name: server:
              {
                inherit name;
                displayname = name;
                expire_date = ""; # The default (null) is written as "None", which SABnzbd warns about daily.
              }
              // server
            )
            {
              newshosting = {
                host = "news.newshosting.com";
                connections = 50;
              };
              frugal = {
                host = "news.frugalusenet.com";
                connections = 30;
                priority = 1;
              };
              frugal-bonus = {
                host = "bonus.frugalusenet.com";
                connections = 10;
                priority = 2;
              };
              # The block: only what the others miss. Off while it refuses every login ("502 Access denied to your
              # node or block quota exceeded"): SABnzbd keeps a refusing server active and holds each article the
              # others lack for it, so every job stalled at 99%. Re-enable once its portal shows an active block.
              blocknews = {
                host = "usnews.blocknews.net";
                connections = 10;
                priority = 3;
                enable = false;
              };
            };
      };
    };

    # No seeding: qBittorrent stops each torrent as soon as it completes (its default share-limit action), which is
    # what the arrs' "Remove Completed" waits for before deleting the torrent and its data once imported. nixarr's -1
    # (seed forever) meant nothing was ever cleaned up. For some seeding later, e.g. ratio 0.2 or 360 minutes.
    qbittorrent.serverConfig.BitTorrent = {
      "Session\\GlobalMaxRatio" = lib.mkForce 0;
      "Session\\GlobalMaxSeedingMinutes" = 0;
      # Files matching these are set to "do not download". qBittorrent reads a comma-separated value as its list.
      ExcludedFileNamesEnabled = true;
      "Session\\ExcludedFileNames" = lib.concatMapStringsSep ", " (
        extension: "*.${extension}"
      ) blockedExtensions;
    };
  };
  users.users = lib.genAttrs [ "sonarr" "radarr" ] (_: {
    extraGroups = [ "sabnzbd-api" ];
  });
  systemd.services = {
    sabnzbd.serviceConfig.LoadCredential = [ "usenet:/data/.secret/usenet.ini" ];

    # Group-writable downloads. With the default 644, fs.protected_hardlinks stops the arrs (group media, not the
    # owner) from hardlinking an import, so they copy it and every seeding torrent is stored twice.
    qbittorrent.serviceConfig.UMask = "0002";

    plex.serviceConfig = {
      # Plex runs under bwrap --die-with-parent. The module's SIGQUIT reaches both: bwrap dies at once and takes Plex
      # with it, 0.1 seconds into a shutdown that needs 2, usually with its databases open. So stop Plex, not bwrap.
      # MAINPID is unset when Plex exited by itself.
      ExecStop = pkgs.writeShellScript "plex-stop" ''
        [ -n "$MAINPID" ] || exit 0
        ${lib.getExe' pkgs.procps "pkill"} -TERM --parent "$MAINPID"
        ${lib.getExe' pkgs.coreutils "tail"} --pid="$MAINPID" -f /dev/null
      '';
      # Debug lines were up to 75% of the journal. Plex keeps them in its own Logs directory.
      LogLevelMax = "info";
    };

    # Indexer API keys, one-time per indexer: sudo install -m 600 /dev/stdin /data/.secret/nzbgeek.api-key <<< '<key>'
    prowlarr-sync-config.serviceConfig.LoadCredential = map (
      name: "${name}:/data/.secret/${name}.api-key"
    ) indexerKeys;
  }
  // lib.genAttrs [ "sonarr-sync-config" "radarr-sync-config" ] (_: {
    after = [ "sabnzbd-api.service" ];
    wants = [ "sabnzbd-api.service" ];
  });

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

    # Usenet, outside the VPN: it's TLS to the provider and never uploads, so there's no swarm to hide from.
    # The arrs' default delay profile already prefers Usenet over torrents.
    sabnzbd = enabled;

    # Public trackers plus the Usenet indexers. List names: sudo nixarr show-prowlarr-schemas indexer | jq '.[].sort_name'
    # Pirate Bay and LimeTorrents return nothing in Radarr's movie categories, so Prowlarr never syncs
    # them there; Knaben (a search aggregator) is Radarr's real source, as YTS is always rejected as LQ.
    prowlarr = enabled // {
      settings-sync = {
        enable-nixarr-apps = true;
        indexers =
          map (sort_name: { inherit sort_name; }) [
            "pirate bay"
            "yts"
            "nyaa si"
            "limetorrents"
            "knaben"
          ]
          ++ map (sort_name: {
            inherit sort_name;
            fields.apiKey.secret = credential "prowlarr-sync-config" sort_name;
          }) indexerKeys;
      };
    };

    sonarr = enabled // {
      settings-sync.downloadClients = [
        (qbittorrent { tvCategory = "sonarr"; })
        (sabnzbd { tvCategory = "sonarr"; })
      ];
    };
    radarr = enabled // {
      settings-sync.downloadClients = [
        (qbittorrent { movieCategory = "radarr"; })
        (sabnzbd { movieCategory = "radarr"; })
      ];
    };

    # Lidarr's download clients and root folders are in nixarrSync.nix: nixarr has no settings-sync for it.
    lidarr = enabled;

    # Not nixarr's bazarr settings-sync: it never actually links Sonarr/Radarr (see nixarrSync.nix).
    bazarr = enabled;

    # One-time: sign in with Plex at :5055. nixarrSync.nix then adds Sonarr and Radarr.
    seerr = enabled;

    # TRaSH guide profiles. Sonarr: 2160p preferred, 1080p fallback. Radarr: 2160p Bluray encodes (lossless Atmos)
    # or WEB-DL, never remuxes, and nothing over 40 GB.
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
          custom_formats = rejectedFormats "sonarr" "ae575f95ab639ba5d15f663bf019e3e8" "WEB-2160p (Combined)";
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
          custom_formats = rejectedFormats "radarr" "d6e9318c875905d6cfb5bee961afcea9" "UHD Bluray + WEB";
        };
      };
    };
  };
}
