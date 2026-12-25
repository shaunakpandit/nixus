# What nixarr's settings-sync doesn't cover, applied on every boot through the apps' local APIs:
# logins, root folders, the arrs' Plex connections, Lidarr's download clients (and Soulseek indexer), track naming
# and clean-edit release profile, Bazarr, qui, and Seerr's Sonarr/Radarr servers.
# Every step checks before it writes, so reruns change nothing.
#
# Logins come from a root-only file outside the repo, two lines: username, then password. One-time:
#   sudo install -m 600 /dev/stdin /data/.secret/nixarr-login <<< $'<username>\n<password>'
# Seerr's first step (sign in with Plex) can't be automated; once done, the next run adds Sonarr/Radarr.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.nixarr) stateDir mediaDir;
  library = "${mediaDir}/library";
  qbittorrentHost = config.vpnNamespaces.wg.namespaceAddress;
  qbittorrentPort = config.nixarr.qbittorrent.qui.internalPort;
  apps = [
    "sonarr"
    "radarr"
    "lidarr"
    "prowlarr"
  ];
  apiBase = app: version: "http://127.0.0.1:${toString config.nixarr.${app}.port}/api/${version}";

  lidarrRootFolders = builtins.toJSON [
    {
      name = "FLAC";
      path = "${library}/music/flacs";
      quality = "Lossless";
    }
    {
      name = "MP3";
      path = "${library}/music/mp3s";
      quality = "Standard";
    }
  ];

  bazarrProfile = builtins.toJSON [
    {
      profileId = 1;
      name = "English";
      items = [
        {
          id = 1;
          language = "en";
          audio_exclude = "False";
          audio_only_include = "False";
          hi = "False";
          forced = "False";
        }
      ];
      cutoff = null;
      mustContain = [ ];
      mustNotContain = [ ];
      originalFormat = false;
      tag = null;
    }
  ];
  # Free providers that need no account.
  bazarrProviders = [
    "podnapisi"
    "gestdown"
    "yifysubtitles"
  ];

  # Sonarr refuses a login without these while local addresses skip it (DisabledForLocalAddresses).
  allowedHosts = "localhost,127.0.0.1,${config.var.hostname},${
    config.var.homelab.${config.var.hostname}
  }";

  script = ''
    set -euo pipefail
    secrets=${stateDir}/secrets
    declare -A base=(
      [sonarr]=${apiBase "sonarr" "v3"}
      [radarr]=${apiBase "radarr" "v3"}
      [lidarr]=${apiBase "lidarr" "v1"}
      [prowlarr]=${apiBase "prowlarr" "v1"}
    )
    # curl that, on an HTTP error, also prints the app's reply to stderr: a bare "400" hides the validation
    # message (e.g. a field out of range), and callers often send the output to /dev/null.
    request() {
      local response
      if ! response=$(curl --fail-with-body -sS "$@"); then
        echo "$response" >&2
        return 1
      fi
      printf '%s\n' "$response"
    }
    # api <app> <method> <path> [curl args...]
    api() {
      local app=$1 method=$2 path=$3
      shift 3
      request -X "$method" -H "X-Api-Key: $(cat "$secrets/$app.api-key")" \
        -H 'Content-Type: application/json' "''${base[$app]}$path" "$@"
    }
    ensure_root_folder() { # <app> <json body with .path>
      api "$1" GET /rootfolder | jq -e --argjson body "$2" 'any(.[]; (.path | rtrimstr("/")) == $body.path)' >/dev/null \
        || api "$1" POST /rootfolder --data "$2" >/dev/null
    }

    ensure_root_folder sonarr '{"path":"${library}/shows"}'
    ensure_root_folder radarr '{"path":"${library}/movies"}'

    jq -c '.[]' <<< '${lidarrRootFolders}' | while read -r folder; do
      quality=$(api lidarr GET /qualityprofile | jq --argjson folder "$folder" '.[] | select(.name == $folder.quality) | .id')
      metadata=$(api lidarr GET /metadataprofile | jq '.[] | select(.name == "Standard") | .id')
      ensure_root_folder lidarr "$(jq -c --argjson quality "$quality" --argjson metadata "$metadata" \
        '{name, path, defaultQualityProfileId: $quality, defaultMetadataProfileId: $metadata,
          defaultMonitorOption: "all", defaultNewItemMonitorOption: "all", defaultTags: []}' <<< "$folder")"
    done

    # nixarr has no settings-sync for Lidarr, nor for any arr's notifications. forceSave skips the connection test,
    # so a client that's down at boot (slskd before its first login) is still added; the app's health checks flag it
    # until it's up. An existing one gets the declared fields back if they drifted. The arrs return secrets as
    # ******** (and keep the stored one when sent back), so those are set on creation and never compared.
    # A new notification gets every event its type supports (onX = supportsOnX).
    ensure_provider() { # <app> <downloadclient|indexer|notification> <implementation> <name> <json object of field values>
      local fill='.fields |= map(.name as $field | if $values | has($field) then .value = $values[$field] else . end)'
      local existing
      existing=$(api "$1" GET "/$2" | jq -c --arg implementation "$3" 'first(.[] | select(.implementation == $implementation)) // empty')
      if [ -z "$existing" ]; then
        api "$1" GET "/$2/schema" \
          | jq --arg implementation "$3" --arg name "$4" --argjson values "$5" \
              ".[] | select(.implementation == \$implementation) | .name = \$name | .enable = true
               | .enableRss = (.supportsRss // false) | .enableAutomaticSearch = (.supportsSearch // false)
               | .enableInteractiveSearch = (.supportsSearch // false)
               | reduce (keys[] | select(startswith(\"supportsOn\"))) as \$key (.; .[\"on\" + (\$key | ltrimstr(\"supportsOn\"))] = .[\$key])
               | $fill" \
          | api "$1" POST "/$2?forceSave=true" --data @- >/dev/null
      elif jq -e --argjson values "$5" \
          'any(.fields[]; .name as $field | .value as $value
               | ($values | has($field)) and $value != "********" and $value != $values[$field])' \
          <<< "$existing" >/dev/null; then
        jq --argjson values "$5" "$fill" <<< "$existing" \
          | api "$1" PUT "/$2/$(jq .id <<< "$existing")?forceSave=true" --data @- >/dev/null
      fi
    }
    # qBittorrent's WebUI whitelists the VPN bridge, so no password.
    ensure_provider lidarr downloadclient QBittorrent qBittorrent \
      '{"host":"${qbittorrentHost}","port":${toString qbittorrentPort},"musicCategory":"lidarr"}'
    ensure_provider lidarr downloadclient Sabnzbd SABnzbd "$(jq -n --arg key "$(cat "$secrets/sabnzbd.api-key")" \
      '{host: "127.0.0.1", port: ${toString config.nixarr.sabnzbd.guiPort}, apiKey: $key, musicCategory: "lidarr"}')"
    ${lib.optionalString config.services.slskd.enable ''
      # Soulseek through the Tubifarry plugin (slskd.nix), on the VPN bridge.
      # systemd ignores leading whitespace in env files, so allow it here too.
      slskd_key=$(sed -n 's/^[[:space:]]*SLSKD_API_KEY=//p' ${config.services.slskd.environmentFile} 2>/dev/null || true)
      if [ -n "$slskd_key" ]; then
        slskd=$(jq -n --arg key "$slskd_key" \
          '{baseUrl: "http://${qbittorrentHost}:${toString config.services.slskd.settings.web.port}", apiKey: $key}')
        # Skip peers already holding 100+ queued requests: they answer "overwhelmed" or never start.
        ensure_provider lidarr indexer SlskdIndexer Soulseek "$(jq -c '. + {maximumPeerQueueLength: 100}' <<< "$slskd")"
        # Fail a release stuck in a peer's queue (or stalled) for 2 hours, so Lidarr blocklists it and tries
        # another peer; unset, a peer that never sends holds the album forever.
        ensure_provider lidarr downloadclient SlskdClient Soulseek "$(jq -c '. + {timeout: 2}' <<< "$slskd")"
        # Tubifarry learns slskd's download folder only in its connection test, which forceSave skips; without it
        # every finished download points at "/<folder>" and sits in the queue. Re-save with the test once slskd
        # reaches the Soulseek server (it needs a few seconds after boot).
        client=$(api lidarr GET /downloadclient | jq -c 'first(.[] | select(.implementation == "SlskdClient"))')
        for attempt in {1..12}; do
          api lidarr PUT "/downloadclient/$(jq .id <<< "$client")" --data "$client" >/dev/null && break
          [ "$attempt" = 12 ] && echo "slskd never passed Lidarr's test; Soulseek downloads won't import" >&2
          sleep 10
        done
      else
        echo "no SLSKD_API_KEY in ${config.services.slskd.environmentFile}; skipping Lidarr's Soulseek" >&2
      fi
    ''}
    ${lib.optionalString (config.nixarr.plex.enable && config.sops.secrets ? plex_token) ''
      # Plex's own library scanning is off, so without this, imports never show up until a manual scan.
      plex=$(jq -n --arg token "$(cat ${config.sops.secrets.plex_token.path})" \
        '{host: "127.0.0.1", port: 32400, authToken: $token, updateLibrary: true}')
      for app in sonarr radarr lidarr; do
        ensure_provider "$app" notification PlexServer Plex "$plex"
      done
    ''}

    # Lidarr ships with renaming off, which skips its track format (album folder included) and drops every
    # track loose in the artist folder, so Plex merges an artist's albums into one.
    naming=$(api lidarr GET /config/naming)
    if jq -e '.renameTracks | not' <<< "$naming" >/dev/null; then
      jq '.renameTracks = true' <<< "$naming" | api lidarr PUT "/config/naming/$(jq .id <<< "$naming")" --data @- >/dev/null
    fi

    # Reject downloads that name themselves clean edits; Clean Bandit is an artist. This can't stop Lidarr matching
    # explicit files to a clean MusicBrainz release (their track lists are identical); pin those per album.
    clean='/\b(clean(?!\s*bandit)|edited|censored)\b/i'
    if ! api lidarr GET /releaseprofile | jq -e --arg term "$clean" 'any(.[]; .ignored | index($term))' >/dev/null; then
      jq -n --arg term "$clean" '{enabled: true, required: [], ignored: [$term], indexerId: 0, tags: []}' \
        | api lidarr POST /releaseprofile --data @- >/dev/null
    fi

    # nixarr's bazarr settings-sync posts JSON, which Bazarr ignores (it reads form fields), so it never links.
    bazarr() {
      request -X POST -H "X-API-KEY: $(cat "$secrets/bazarr.api-key")" \
        http://127.0.0.1:${toString config.nixarr.bazarr.port}/api/system/settings "$@"
    }
    bazarr --data-urlencode settings-general-use_sonarr=true --data-urlencode settings-general-use_radarr=true \
      --data-urlencode "settings-sonarr-apikey=$(cat "$secrets/sonarr.api-key")" \
      --data-urlencode "settings-radarr-apikey=$(cat "$secrets/radarr.api-key")" \
      --data-urlencode languages-enabled=en --data-urlencode 'languages-profiles=${bazarrProfile}' \
      --data-urlencode settings-general-serie_default_enabled=true --data-urlencode settings-general-serie_default_profile=1 \
      --data-urlencode settings-general-movie_default_enabled=true --data-urlencode settings-general-movie_default_profile=1 \
      ${lib.concatMapStringsSep " " (
        provider: "--data-urlencode settings-general-enabled_providers=${provider}"
      ) bazarrProviders}

    login=/data/.secret/nixarr-login
    if [ -r "$login" ]; then
      { read -r username; read -r password; } < "$login"
      for app in ${toString apps}; do
        api "$app" GET /config/host \
          | jq --arg username "$username" --arg password "$password" --arg hosts '${allowedHosts}' \
              '.authenticationMethod = "forms" | .username = $username | .password = $password
               | .passwordConfirmation = $password | .allowedHosts = $hosts' \
          | api "$app" PUT /config/host/1 --data @- >/dev/null
      done
      bazarr --data-urlencode settings-auth-type=form --data-urlencode "settings-auth-username=$username" \
        --data-urlencode "settings-auth-password=$password"
    else
      echo "no $login; skipping logins and qui" >&2
    fi

    seerr=http://127.0.0.1:${toString config.nixarr.seerr.port}/api/v1
    if curl -fsS $seerr/settings/public | jq -e .initialized >/dev/null; then
      seerr_api() {
        local method=$1 path=$2
        shift 2
        request -X "$method" -H "X-Api-Key: $(jq -r .main.apiKey ${stateDir}/seerr/settings.json)" \
          -H 'Content-Type: application/json' "$seerr$path" "$@"
      }
      # seerr_server <app> <port> <root folder> <quality profile> <extra json>
      seerr_server() {
        local profile
        profile=$(api "$1" GET /qualityprofile | jq --arg name "$4" '.[] | select(.name == $name) | .id')
        # The profiles come from recyclarr, whose first run is on its daily timer.
        if [ -z "$profile" ]; then
          echo "seerr: $1 has no '$4' profile yet; run recyclarr, then restart this service" >&2
        else
          local existing
          existing=$(seerr_api GET "/settings/$1")
          if jq -e 'length == 0' <<< "$existing" >/dev/null; then
            jq -n --arg app "$1" --argjson port "$2" --arg key "$(cat "$secrets/$1.api-key")" \
              --arg root "$3" --argjson profile "$profile" --arg profileName "$4" --argjson extra "$5" \
              '{name: ($app | (.[0:1] | ascii_upcase) + .[1:]), hostname: "127.0.0.1", port: $port, apiKey: $key,
                useSsl: false, baseUrl: "", activeProfileId: $profile, activeProfileName: $profileName,
                activeDirectory: $root, is4k: false, isDefault: true, externalUrl: "", syncEnabled: true,
                preventSearch: false, tags: []} + $extra' \
              | seerr_api POST "/settings/$1" --data @- >/dev/null
          # A profile switch here must reach the server Seerr already has, or its requests keep the old one.
          # Seerr's API schema marks id read-only and rejects a body carrying it (400).
          elif jq -e --argjson profile "$profile" '.[0].activeProfileId != $profile' <<< "$existing" >/dev/null; then
            jq --argjson profile "$profile" --arg profileName "$4" \
              '.[0] | del(.id) | .activeProfileId = $profile | .activeProfileName = $profileName' <<< "$existing" \
              | seerr_api PUT "/settings/$1/$(jq '.[0].id' <<< "$existing")" --data @- >/dev/null
          fi
        fi
      }
      seerr_server radarr ${toString config.nixarr.radarr.port} ${library}/movies "UHD Bluray + WEB" \
        '{"minimumAvailability":"released"}'
      seerr_server sonarr ${toString config.nixarr.sonarr.port} ${library}/shows "WEB-2160p (Combined)" \
        '{"seriesType":"standard","animeSeriesType":"anime","enableSeasonFolders":true,"activeAnimeProfileId":null}'
    fi

    # Last, because it's the step most likely to need a hand (an account under another name).
    if [ -r "$login" ]; then
      qui=http://127.0.0.1:${toString config.nixarr.qbittorrent.webuiPort}
      qui_cli() {
        runuser -u qbittorrent -- ${lib.getExe' config.nixarr.qbittorrent.qui.package "qui"} "$@" \
          --config-dir ${stateDir}/qbittorrent/qui
      }
      credentials=$(jq -n --arg username "$username" --arg password "$password" '{$username, $password}')
      if curl -fsS $qui/api/auth/check-setup | jq -e .setupRequired >/dev/null; then
        qui_cli create-user --username "$username" --password "$password"
      fi
      jar=$(mktemp)
      trap 'rm -f "$jar"' EXIT
      if ! curl -fsS -c "$jar" -H 'Content-Type: application/json' --data "$credentials" $qui/api/auth/login >/dev/null; then
        qui_cli change-password --username "$username" --new-password "$password" \
          || echo "qui: its account isn't named $username; set it with qui change-password" >&2
        curl -fsS -c "$jar" -H 'Content-Type: application/json' --data "$credentials" $qui/api/auth/login >/dev/null
      fi
      if ! curl -fsS -b "$jar" $qui/api/instances | jq -e 'length > 0' >/dev/null; then
        # qui refuses writes without X-Requested-With (CSRF guard).
        curl -fsS -b "$jar" -H 'X-Requested-With: XMLHttpRequest' -H 'Content-Type: application/json' $qui/api/instances \
          --data '{"name":"qBittorrent","host":"http://${qbittorrentHost}:${toString qbittorrentPort}","username":"","password":""}' >/dev/null
      fi
    fi
  '';

  waitsFor =
    map (app: "${app}-api.service") (
      apps
      ++ [
        "bazarr"
        "sabnzbd"
      ]
    )
    ++ [
      "qui.service"
      "seerr.service"
    ];
in
{
  systemd.tmpfiles.rules = [ "z /data/.secret/nixarr-login 0600 root root -" ];

  systemd.services.nixarr-extra-sync = {
    description = "Apply the nixarr settings its own settings-sync doesn't cover";
    after = waitsFor ++ [ "recyclarr.service" ];
    wants = waitsFor;
    wantedBy = [ "multi-user.target" ];
    path = with pkgs; [
      curl
      jq
      util-linux
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    inherit script;
  };
}
