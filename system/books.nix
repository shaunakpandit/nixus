# Audiobookshelf (podcasts and audiobooks) and Shelfmark (searches Prowlarr and sends books and audiobooks to
# SABnzbd or qBittorrent). Shelfmark files audiobooks into Audiobookshelf's library and ebooks into Grimmory's
# Bookdrop (containers/grimmory.nix). Both log in with the nixarr login (nixarrSync.nix).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.nixarr) stateDir mediaDir;
  library = "${mediaDir}/library";
  rama = config.var.homelab.${config.var.hostname};
  audiobookshelf = "http://127.0.0.1:${toString config.nixarr.audiobookshelf.port}";
  shelfmark = "http://127.0.0.1:${toString config.nixarr.shelfmark.port}";
  secretsEnv = "/run/shelfmark/secrets.env";
  # Optional. With it, Shelfmark searches Hardcover's metadata and downloads every book on your Hardcover
  # "Want to Read" shelf as an EPUB (Goodreads has no API; import its CSV export into Hardcover). One-time:
  #   sudo install -m 600 /dev/stdin /data/.secret/hardcover.api-key <<< '<hc_pat_... from hardcover.app/account/api>'
  hardcoverKey = "/data/.secret/hardcover.api-key";

  # Subscribed in Audiobookshelf; each new episode downloads when it's published.
  podcasts = [
    "https://rss.libsyn.com/shows/604590/destinations/5264190.xml" # Sean Carroll's Mindscape
  ];
  # A new subscription also downloads this many of its latest episodes.
  backlog = 5;

  libraries = builtins.toJSON [
    {
      name = "Podcasts";
      mediaType = "podcast";
      provider = "itunes";
      folders = [ { fullPath = "${library}/podcasts"; } ];
    }
    {
      name = "Audiobooks";
      mediaType = "book";
      provider = "audible";
      folders = [ { fullPath = "${library}/audiobooks"; } ];
    }
  ];
in
{
  nixarr = {
    audiobookshelf = {
      enable = true;
      openFirewall = true;
      host = "0.0.0.0";
    };
    shelfmark = {
      enable = true;
      openFirewall = true;
      host = "0.0.0.0";
    };
  };

  services.sabnzbd.settings.categories.shelfmark = {
    name = "shelfmark";
    dir = "${mediaDir}/usenet/shelfmark";
  };

  services.shelfmark.environment = {
    AUTH_METHOD = "builtin";
    PROWLARR_ENABLED = "true";
    PROWLARR_URL = "http://127.0.0.1:${toString config.nixarr.prowlarr.port}";
    # qBittorrent's WebUI whitelists the VPN bridge, so no password.
    PROWLARR_TORRENT_CLIENT = "qbittorrent";
    QBITTORRENT_URL = "http://${config.vpnNamespaces.wg.namespaceAddress}:${toString config.nixarr.qbittorrent.qui.internalPort}";
    QBITTORRENT_CATEGORY = "shelfmark";
    PROWLARR_USENET_CLIENT = "sabnzbd";
    SABNZBD_URL = "http://127.0.0.1:${toString config.nixarr.sabnzbd.guiPort}";
    SABNZBD_CATEGORY = "shelfmark";
    # No seeding, like the arrs (nixarr.nix): copy the files out, then drop the torrent and its data.
    PROWLARR_TORRENT_ACTION = "remove_and_delete";
    HARDLINK_TORRENTS = "false";
    HARDLINK_TORRENTS_AUDIOBOOK = "false";
    INGEST_DIR = "${library}/bookdrop";
    DESTINATION_AUDIOBOOK = "${library}/audiobooks";
    CALIBRE_WEB_URL = "http://${rama}:6060";
    AUDIOBOOK_LIBRARY_URL = "http://${rama}:${toString config.nixarr.audiobookshelf.port}";
    # Used only once hardcoverKey exists.
    HARDCOVER_SYNC_CONTENT_TYPE = "ebook";
  };

  systemd.tmpfiles.rules = [ "z ${hardcoverKey} 0600 root root -" ];

  systemd.services = {
    # nixarr lets Audiobookshelf write only its state dir, so podcast downloads would fail.
    audiobookshelf.serviceConfig.ReadWritePaths = [
      "${library}/podcasts"
      "${library}/audiobooks"
    ];

    # Shelfmark reads settings only from its environment, so its API keys are written to a root-only env file.
    shelfmark = {
      requires = [ "shelfmark-secrets.service" ];
      after = [ "shelfmark-secrets.service" ];
      serviceConfig.EnvironmentFile = secretsEnv;
    };
    shelfmark-secrets = {
      description = "Write Shelfmark's API keys";
      after = [
        "prowlarr-api.service"
        "sabnzbd-api.service"
      ];
      wants = [
        "prowlarr-api.service"
        "sabnzbd-api.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        UMask = "0077";
      };
      script = ''
        secrets=${stateDir}/secrets
        [ -s "$secrets/shelfmark.api-key" ] || ${lib.getExe pkgs.openssl} rand -hex 32 > "$secrets/shelfmark.api-key"
        mkdir -p ${dirOf secretsEnv}
        printf 'SHELFMARK_API_KEY=%s\nPROWLARR_API_KEY=%s\nSABNZBD_API_KEY=%s\n' \
          "$(cat "$secrets/shelfmark.api-key")" "$(cat "$secrets/prowlarr.api-key")" \
          "$(cat "$secrets/sabnzbd.api-key")" > ${secretsEnv}
        if [ -s ${hardcoverKey} ]; then
          printf 'HARDCOVER_API_KEY=%s\nHARDCOVER_ENABLED=true\nMETADATA_PROVIDER=hardcover\nHARDCOVER_SYNC_ENABLED=true\nAUTO_DOWNLOAD_ENABLED=true\n' \
            "$(cat ${hardcoverKey})" >> ${secretsEnv}
        fi
      '';
    };

    # Accounts, libraries, and podcast subscriptions. Every step checks before it writes, so reruns change nothing.
    books-sync = {
      description = "Set up Audiobookshelf and Shelfmark accounts, libraries, and podcasts";
      after = [
        "audiobookshelf.service"
        "shelfmark.service"
      ];
      wants = [
        "audiobookshelf.service"
        "shelfmark.service"
      ];
      wantedBy = [ "multi-user.target" ];
      path = with pkgs; [
        curl
        jq
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        set -euo pipefail
        login=/data/.secret/nixarr-login
        if [ ! -r "$login" ]; then
          echo "no $login; skipping" >&2
          exit 0
        fi
        { read -r username; read -r password; } < "$login"
        credentials=$(jq -n --arg username "$username" --arg password "$password" '{$username, $password}')
        # Both answer a few seconds after their units start.
        curl -fsS --retry 30 --retry-delay 2 --retry-all-errors -o /dev/null ${audiobookshelf}/healthcheck
        curl -fsS --retry 30 --retry-delay 2 --retry-all-errors -o /dev/null ${shelfmark}/api/health

        # The first account is created through the setup page's /init and is the root (admin) user.
        if curl -fsS ${audiobookshelf}/status | jq -e '.isInit | not' >/dev/null; then
          jq '{newRoot: .}' <<< "$credentials" \
            | curl -fsS -H 'Content-Type: application/json' --data @- ${audiobookshelf}/init >/dev/null
        fi
        if ! token=$(curl -fsS -H 'Content-Type: application/json' --data "$credentials" ${audiobookshelf}/login \
            | jq -er .user.accessToken); then
          echo "audiobookshelf: login as $username failed; its root account has another name or password" >&2
          exit 1
        fi
        abs() { # <method> <path> [curl args...]
          local method=$1 path=$2
          shift 2
          curl -fsS -X "$method" -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
            "${audiobookshelf}/api$path" "$@"
        }

        jq -c '.[]' <<< '${libraries}' | while read -r wanted; do
          abs GET /libraries | jq -e --argjson wanted "$wanted" \
            'any(.libraries[]; .folders[0].fullPath == $wanted.folders[0].fullPath)' >/dev/null \
            || abs POST /libraries --data "$wanted" >/dev/null
        done

        podcasts=$(abs GET /libraries | jq -c '.libraries[] | select(.mediaType == "podcast")')
        library_id=$(jq -r .id <<< "$podcasts")
        subscribed=$(abs GET "/libraries/$library_id/items?limit=0" | jq -c '[.results[].media.metadata.feedUrl]')
        for feed in ${lib.escapeShellArgs podcasts}; do
          jq -e --arg feed "$feed" 'index($feed)' <<< "$subscribed" >/dev/null && continue
          podcast=$(jq -n --arg feed "$feed" '{rssFeed: $feed}' | abs POST /podcasts/feed --data @- | jq -c .podcast)
          item=$(jq --argjson library "$podcasts" \
              '{libraryId: $library.id, folderId: $library.folders[0].id,
                path: ($library.folders[0].fullPath + "/" + (.metadata.title | gsub("/"; "-"))),
                media: {metadata: .metadata, autoDownloadEpisodes: true}}' <<< "$podcast" \
            | abs POST /podcasts --data @- | jq -r .id)
          jq '.episodes | sort_by(-.publishedAt) | .[:${toString backlog}]' <<< "$podcast" \
            | abs POST "/podcasts/$item/download-episodes" --data @- >/dev/null
        done

        # Shelfmark's API key acts as an admin even before any user exists; the first user is made an admin.
        shelfmark() { # <method> <path> [curl args...]
          local method=$1 path=$2
          shift 2
          curl -fsS -X "$method" -H "X-Api-Key: $(cat ${stateDir}/secrets/shelfmark.api-key)" \
            -H 'Content-Type: application/json' "${shelfmark}/api$path" "$@"
        }
        if ! shelfmark GET /admin/users | jq -e --arg username "$username" 'any(.[]; .username == $username)' >/dev/null; then
          jq '. + {role: "admin"}' <<< "$credentials" | shelfmark POST /admin/users --data @- >/dev/null
        fi
      '';
    };
  };
}
