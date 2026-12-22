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
  ebookAudit = pkgs.callPackage ../packages/ebook-audit.nix { };
  # Rejected downloads and the log of every verdict, for spotting which sources send bad copies.
  auditDir = "${library}/audit";
  shelfmark = "http://127.0.0.1:${toString config.nixarr.shelfmark.port}";
  secretsEnv = "/run/shelfmark/secrets.env";

  # Subscribed in Audiobookshelf; each new episode downloads when it's published.
  podcasts = [
    "https://rss.libsyn.com/shows/604590/destinations/5264190.xml" # Sean Carroll's Mindscape
  ];
  # How many of each podcast's latest episodes are kept downloaded; null for every episode.
  backlog = null;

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
      # Within a source, torrents rank below every other copy; a failed download may be retried with 8 releases
      # rather than 3, so a few rejected LibGen copies still leave room for Usenet and then torrents; and a failed
      # request isn't revived once its book has arrived through another request.
      package = pkgs.shelfmark.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../packages/shelfmark-auto-download.patch ];
      });
    };
  };

  environment.systemPackages = [ ebookAudit ];
  systemd.tmpfiles.rules = [ "d ${auditDir} 2775 shelfmark media -" ];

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
    # Hardcover's metadata for search, and every book on its "Want to Read" shelf downloaded as an EPUB.
    # Goodreads has no API; import its CSV export into Hardcover.
    HARDCOVER_ENABLED = "true";
    METADATA_PROVIDER = "hardcover";
    HARDCOVER_SYNC_ENABLED = "true";
    HARDCOVER_SYNC_CONTENT_TYPE = "ebook";
    AUTO_DOWNLOAD_ENABLED = "true";
    # Book-level requests made outside the Hardcover sync (UI or API) need the request workflow, and a
    # shelf import can leave far more than the default 20 pending at once.
    REQUESTS_ENABLED = "true";
    MAX_PENDING_REQUESTS_PER_USER = "1000";
    # The defaults plus PDF: most textbooks and papers exist only as PDFs, and Grimmory reads them.
    SUPPORTED_FORMATS = "epub,mobi,azw3,fb2,djvu,cbz,cbr,pdf";
    # LibGen's own search (not Anna's Archive, which is gone), then Prowlarr: Usenet first and torrents last, as
    # torrents sent the most scanned and badly converted copies (the patch above). Mirrors come from sops
    # (LIBGEN_MIRROR_URLS).
    LIBGEN_SEARCH_ENABLED = "true";
    AUTO_DOWNLOAD_EBOOK_SOURCE_PRIORITY = builtins.toJSON [
      { id = "libgen"; }
      { id = "prowlarr"; }
    ];
    # Every ebook is audited as it lands in Bookdrop. A bad one (bold or tiny text, odd spacing, no chapter list,
    # OCR damage, a scan, a sample, the wrong book) is moved to ${auditDir}/rejected and the download fails, so
    # Shelfmark tries the next release 10 minutes later instead of waiting days.
    CUSTOM_SCRIPT = lib.getExe ebookAudit;
    CUSTOM_SCRIPT_JSON_PAYLOAD = "true";
    EBOOK_AUDIT_DIR = auditDir;
    AUTO_DOWNLOAD_FAILURE_RETRY_MINUTES = "10";
    # gunicorn waits 30 seconds for open connections (any browser tab holds one), past the 10 seconds systemd allows
    # (system/boot.nix), so every restart ended in SIGKILL.
    GUNICORN_CMD_ARGS = "--graceful-timeout 5";
  };

  # In secrets/rama.yaml: the hc_pat_... token from hardcover.app/account/api, and comma-separated LibGen
  # mirrors (kept out of this public repo).
  sops.secrets = lib.genAttrs [ "hardcover_api_key" "libgen_mirror_urls" ] (_: {
    restartUnits = [
      "shelfmark-secrets.service"
      "shelfmark.service"
    ];
  });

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
        "sops-install-secrets.service"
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
        printf 'SHELFMARK_API_KEY=%s\nPROWLARR_API_KEY=%s\nSABNZBD_API_KEY=%s\nHARDCOVER_API_KEY=%s\nLIBGEN_MIRROR_URLS=%s\n' \
          "$(cat "$secrets/shelfmark.api-key")" "$(cat "$secrets/prowlarr.api-key")" \
          "$(cat "$secrets/sabnzbd.api-key")" "$(cat ${config.sops.secrets.hardcover_api_key.path})" \
          "$(cat ${config.sops.secrets.libgen_mirror_urls.path})" > ${secretsEnv}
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
        if ! user=$(curl -fsS -H 'Content-Type: application/json' --data "$credentials" ${audiobookshelf}/login \
            | jq -ec .user); then
          echo "audiobookshelf: login as $username failed; its root account has another name or password" >&2
          exit 1
        fi
        token=$(jq -er .accessToken <<< "$user")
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
          jq --argjson library "$podcasts" \
            '{libraryId: $library.id, folderId: $library.folders[0].id,
              path: ($library.folders[0].fullPath + "/" + (.metadata.title | gsub("/"; "-"))),
              media: {metadata: .metadata, autoDownloadEpisodes: true}}' <<< "$podcast" \
            | abs POST /podcasts --data @- >/dev/null
        done

        # Every run, so existing subscriptions catch up too. Audiobookshelf skips an episode already queued.
        abs GET "/libraries/$library_id/items?limit=0" | jq -r '.results[].id' | while read -r item; do
          current=$(abs GET "/items/$item")
          if ! feed=$(jq '{rssFeed: .media.metadata.feedUrl}' <<< "$current" | abs POST /podcasts/feed --data @- | jq -c .podcast); then
            echo "audiobookshelf: feed of $item unreachable; skipping" >&2
            continue
          fi
          # The feed lookup names the artwork `image`, but creating a podcast only fetches `imageUrl`.
          if jq -e '.media.coverPath == null' <<< "$current" >/dev/null; then
            jq '{url: .metadata.image}' <<< "$feed" | abs POST "/items/$item/cover" --data @- >/dev/null || true
          fi
          # Through stdin: a whole feed is past the 128 KB a single argument may hold.
          missing=$(printf '%s\n%s' "$current" "$feed" | jq -cs \
            '[.[0].media.episodes[].enclosure.url] as $had | .[1].episodes | sort_by(-.publishedAt)
              | .[:${builtins.toJSON backlog}] | map(select(.enclosure.url as $url | $had | index($url) | not))')
          [ "$missing" = "[]" ] || abs POST "/podcasts/$item/download-episodes" --data @- <<< "$missing" >/dev/null
        done

        # A key that doesn't expire, for media-status (mediaStatus.nix). Audiobookshelf shows it only once, on creation.
        abs_key=${stateDir}/secrets/audiobookshelf.api-key
        if [ ! -s "$abs_key" ]; then
          (umask 077; jq '{name: "media-status", userId: .id, isActive: true}' <<< "$user" \
            | abs POST /api-keys --data @- | jq -er .apiKey.apiKey > "$abs_key")
        fi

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
