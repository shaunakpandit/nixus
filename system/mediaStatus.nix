# Monitoring for the media stack, read by thoth's glance Media page (containers/monitoring.nix):
# - Prometheus here, scraping nixarr's exporters (exportarr, node, wireguard, qBittorrent) plus SABnzbd's, all on
#   localhost, with recording rules for the library counts and alert rules for the Problems list.
# - media-status: every minute, the open requests across Seerr, Lidarr, Shelfmark and Audiobookshelf, normalised by
#   mediaStatus.jq into one status.json (served on statusPort), plus the library counts exportarr can't see
#   (audiobooks, podcasts, ebooks) as node-exporter textfile metrics.
# The API keys stay on rama: glance only reads status.json and Prometheus, neither of which needs a login.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.nixarr) stateDir mediaDir;
  library = "${mediaDir}/library";
  secrets = "${stateDir}/secrets";
  statusDir = "/run/media-status";
  statusPort = 9097;
  local = app: "http://127.0.0.1:${toString config.nixarr.${app}.port}";
  exporters = config.services.prometheus.exporters;
  kinds = [
    "movie"
    "tv"
    "music"
    "audiobook"
    "podcast"
    "ebook"
  ];

  script = ''
    # Not -e (which NixOS sets on every script): one source failing must not stop the others.
    set +e -uo pipefail
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    get() { curl -fsS --max-time 30 "$@"; }

    seerr() {
      get -H "X-Api-Key: $(jq -r .main.apiKey ${stateDir}/seerr/settings.json)" "${local "seerr"}/api/v1$1"
    }
    # Requests carry only a TMDB id, so each open one is looked up for its title (Seerr caches TMDB).
    source_seerr() {
      for filter in pending unavailable failed; do
        seerr "/request?take=100&filter=$filter" | jq -c '.results[]'
      done | while read -r request; do
        media=$(jq -r '.type + "/" + (.media.tmdbId | tostring)' <<< "$request")
        title=$(seerr "/$media" | jq -r '.title // .name') || title="TMDB $media"
        jq -c --arg title "$title" '. + {$title}' <<< "$request"
      done | jq -s .
    }

    lidarr() {
      get -H "X-Api-Key: $(cat ${secrets}/lidarr.api-key)" "${local "lidarr"}/api/v1$1"
    }
    source_lidarr() {
      { lidarr '/queue?pageSize=200&includeArtist=true&includeAlbum=true'; lidarr '/wanted/missing?pageSize=1'; } \
        | jq -s '{queue: .[0].records, wanted: .[1].totalRecords}'
    }

    shelfmark() {
      get -H "X-Api-Key: $(cat ${secrets}/shelfmark.api-key)" "${local "shelfmark"}/api$1"
    }
    source_shelfmark() {
      { shelfmark /status; shelfmark /admin/requests; } | jq -s '{status: .[0], requests: .[1]}'
    }

    # The key is created by books-sync (books.nix).
    abs() {
      get -H "Authorization: Bearer $(cat ${secrets}/audiobookshelf.api-key)" "${local "audiobookshelf"}/api$1"
    }
    source_podcasts() {
      abs /libraries | jq -r '.libraries[] | select(.mediaType == "podcast") | .id' \
        | while read -r id; do abs "/libraries/$id/episode-downloads"; done | jq -s .
    }
    source_library() {
      abs /libraries | jq -r '.libraries[] | [.id, if .mediaType == "podcast" then "podcast" else "audiobook" end] | @tsv' \
        | while IFS=$'\t' read -r id kind; do abs "/libraries/$id/stats" | jq -c --arg kind "$kind" '. + {$kind}'; done \
        | jq -s .
    }

    # Each source runs in its own subshell, as a plain statement so its `set -e` holds. A failure leaves null
    # and a line in errors, and the other sources still report.
    for source in seerr lidarr shelfmark podcasts library; do
      ( set -e; "source_$source" ) > "$work/$source.json" 2> "$work/$source.err"
      if [ $? -eq 0 ] && jq -e . "$work/$source.json" > /dev/null 2>&1; then
        echo "media_status_source_up{source=\"$source\"} 1" >> "$work/up"
      else
        echo "media_status_source_up{source=\"$source\"} 0" >> "$work/up"
        echo null > "$work/$source.json"
        jq -Rn --arg source "$source" '$source + ": " + ([inputs] | join(" ") | .[:300])' "$work/$source.err" >> "$work/errors"
      fi
    done

    jq -n --argjson now "$(date +%s)" \
      --slurpfile seerr "$work/seerr.json" --slurpfile lidarr "$work/lidarr.json" \
      --slurpfile shelfmark "$work/shelfmark.json" --slurpfile podcasts "$work/podcasts.json" \
      --slurpfile errors <(cat "$work/errors" 2> /dev/null) \
      '{now: $now, seerr: $seerr[0], lidarr: $lidarr[0], shelfmark: $shelfmark[0], podcasts: $podcasts[0], errors: $errors}' \
      | jq -f ${./mediaStatus.jq} > "$work/status.json"

    # Ebooks are counted by title: the same book in two formats is one.
    ebooks=$(find ${library}/books -type f -regextype posix-extended \
      -iregex '.*\.(${
        lib.replaceStrings [ "," ] [ "|" ] config.services.shelfmark.environment.SUPPORTED_FORMATS
      })' \
      | sed 's/\.[^.]*$//' | sort -u | wc -l)
    ebook_bytes=$(du -sb ${library}/books | cut -f1)
    {
      echo "media_status_updated_seconds $(date +%s)"
      cat "$work/up"
      jq -r --argjson kinds '${builtins.toJSON kinds}' \
        '.requests as $requests | $kinds[] as $kind
         | "media_requests_open{kind=\"\($kind)\"} \([$requests[] | select(.kind == $kind)] | length)"' \
        "$work/status.json"
      jq -r '.[]? | "media_library_items{kind=\"\(.kind)\"} \(if .kind == "podcast" then .numAudioTracks else .totalItems end)",
        "media_library_bytes{kind=\"\(.kind)\"} \(.totalSize)", "media_library_seconds{kind=\"\(.kind)\"} \(.totalDuration)"' \
        "$work/library.json"
      echo "media_library_items{kind=\"ebook\"} $ebooks"
      echo "media_library_bytes{kind=\"ebook\"} $ebook_bytes"
    } > "$work/media.prom"

    mv -f "$work/status.json" ${statusDir}/status.json
    mv -f "$work/media.prom" ${statusDir}/media.prom
  '';

  # Library counts per kind, so glance needs one query: the arrs' from exportarr, the rest from media-status.
  recordPerKind = record: perKind: rest: {
    name = record;
    rules =
      lib.mapAttrsToList (kind: expr: {
        inherit record expr;
        labels = { inherit kind; };
      }) perKind
      ++ [
        {
          inherit record;
          expr = "sum by (kind) (${rest})";
        }
      ];
  };
  alert = name: expr: summary: {
    alert = name;
    inherit expr;
    for = "5m";
    annotations = { inherit summary; };
  };
  rules = {
    groups = [
      (recordPerKind "media:library_items" {
        movie = "sum(radarr_movie_downloaded_total)";
        tv = "sum(sonarr_episode_downloaded_total)";
        music = "sum(lidarr_songs_downloaded_total)";
      } "media_library_items")
      (recordPerKind "media:library_bytes" {
        movie = "sum(radarr_movie_filesize_total)";
        tv = "sum(sonarr_series_filesize_bytes)";
        music = "sum(lidarr_artists_filesize_bytes)";
      } "media_library_bytes")
      {
        name = "media-problems";
        rules = [
          # The arrs' own health checks. ServerSideNotificationService is update news (e.g. "Sonarr v5 is in beta").
          (alert "ArrHealth"
            ''label_replace({__name__=~"(sonarr|radarr|lidarr|prowlarr)_system_health_issues", source!="ServerSideNotificationService"}, "app", "$1", "__name__", "(.+)_system_health_issues") > 0''
            "{{ $labels.app }}: {{ $labels.message }}"
          )
          (alert "AppUnreachable"
            ''label_replace({__name__=~".+_system_status|sabnzbd_status"}, "app", "$1", "__name__", "([a-z]+)_.*") == 0''
            "{{ $labels.app }} isn't answering its API"
          )
          (alert "ExporterDown" "up == 0" "the {{ $labels.job }} exporter is down")
          (alert "MediaStatusSource" "media_status_source_up == 0"
            "media-status can't read {{ $labels.source }} (journalctl -u media-status)"
          )
          (alert "MediaStatusStale"
            "time() - media_status_updated_seconds > 300 or absent(media_status_updated_seconds)"
            "media-status hasn't written for 5 minutes (journalctl -u media-status)"
          )
          (alert "VpnHandshake" "time() - max(wireguard_latest_handshake_seconds) > 300"
            "no WireGuard handshake with the VPN for {{ $value | humanizeDuration }}: torrents are offline"
          )
          (alert "UnitFailed" ''node_systemd_unit_state{state="failed"} == 1'' "{{ $labels.name }} failed")
          (alert "ZpoolUnhealthy" ''node_zfs_zpool_state{state!="online"} > 0''
            "zpool {{ $labels.zpool }} is {{ $labels.state }}"
          )
          (alert "MediaDiskFull"
            ''node_filesystem_avail_bytes{mountpoint="${mediaDir}"} / node_filesystem_size_bytes{mountpoint="${mediaDir}"} < 0.1''
            "${mediaDir} is over 90% full"
          )
        ];
      }
    ];
  };
in
{
  nixarr.exporters.enable = true;

  services = {
    prometheus = {
      enable = true;
      # Few series, and library growth needs history.
      retentionTime = "1y";
      globalConfig = {
        scrape_interval = "1m";
        evaluation_interval = "1m";
      };
      scrapeConfigs =
        lib.mapAttrsToList
          (job: port: {
            job_name = job;
            static_configs = [ { targets = [ "127.0.0.1:${toString port}" ]; } ];
          })
          {
            sonarr = exporters.exportarr-sonarr.port;
            radarr = exporters.exportarr-radarr.port;
            lidarr = exporters.exportarr-lidarr.port;
            prowlarr = exporters.exportarr-prowlarr.port;
            sabnzbd = exporters.exportarr-sabnzbd.port;
            node = exporters.node.port;
            # nixarr proxies these two out of the VPN namespace with nginx.
            wireguard = config.nixarr.wireguard.exporter.port;
            qbittorrent = config.nixarr.qbittorrent.exporter.port;
          };
      rules = [ (builtins.toJSON rules) ];

      exporters = lib.mkMerge [
        {
          # nixarr has no SABnzbd exporter. Every exportarr defaults to 9708 (Radarr's).
          exportarr-sabnzbd = {
            enable = true;
            port = 9712;
            url = "http://127.0.0.1:${toString config.nixarr.sabnzbd.guiPort}";
            apiKeyFile = "${secrets}/sabnzbd.api-key";
          };
          node.extraFlags = [ "--collector.textfile.directory=${statusDir}" ];
        }
        # At info, each logs every request of every scrape: 45,000 journal lines a day.
        (lib.genAttrs
          (map (app: "exportarr-${app}") [
            "sonarr"
            "radarr"
            "lidarr"
            "prowlarr"
            "sabnzbd"
          ])
          (_: {
            environment.LOG_LEVEL = "warn";
          })
        )
      ];
    };

    nginx = {
      enable = true;
      virtualHosts.media-status = {
        listen = [
          {
            addr = "0.0.0.0";
            port = statusPort;
          }
        ];
        locations."= /status.json".alias = "${statusDir}/status.json";
      };
    };
  };

  # Glance (thoth) reads both over the LAN. The exporters stay closed: Prometheus scrapes them on localhost.
  networking.firewall.allowedTCPPorts = [
    config.services.prometheus.port
    statusPort
  ];

  systemd.tmpfiles.rules = [ "d ${statusDir} 0755 root root -" ];

  systemd.services = {
    prometheus-exportarr-sabnzbd-exporter = {
      after = [ "sabnzbd-api.service" ];
      wants = [ "sabnzbd-api.service" ];
    };

    # Root, for the apps' API keys in ${secrets} (and Seerr's in its settings.json).
    media-status = {
      description = "Collect open media requests and library counts for glance";
      startAt = "minutely";
      path = with pkgs; [
        curl
        jq
        findutils
        coreutils
        gnused
      ];
      serviceConfig.Type = "oneshot";
      inherit script;
    };
  };
}
