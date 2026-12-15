# Dispatcharr: the IPTV provider's sports channels as a virtual HDHomeRun tuner in Plex Live TV.
# dispatcharr-sync configures both sides through their APIs after boot and hourly, checking before it writes:
# Dispatcharr's admin (the nixarr login), the provider's guide and Xtream account, only the groups matching
# `sports`, then Plex's tuner, DVR, and channel map. Web UI at :9191.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = 9191;
  dispatcharr = "http://127.0.0.1:${toString port}";
  # Matched against the provider's group names, of ~800 groups with 50,000 channels. The US 24/7 sports networks
  # plus the main leagues' game slots: ~460 channels. "PPV" groups are event slots named for what's on, without
  # guide data; ESPN+ and FLO alone hold 2,900 of them, too many for Plex's guide.
  sports = "^US\\| (SPORT|NFL PPV|NBA PPV|NHL PPV|MLB PPV|NCAAF PPV|NCAAB PPV|UFC PPV)";
  # The plan's connection limit; Dispatcharr shows Plex this many tuners.
  maxStreams = 1;
  secrets = [
    "iptv_url"
    "iptv_username"
    "iptv_password"
    "plex_token"
  ];
  secret = name: config.sops.secrets.${name}.path;

  script = ''
    set -euo pipefail
    # curl that, on an HTTP error, also prints the reply: a bare "400" hides the validation message.
    request() {
      local response
      if ! response=$(curl --fail-with-body -sS "$@"); then
        echo "$response" >&2
        return 1
      fi
      printf '%s\n' "$response"
    }

    login=/data/.secret/nixarr-login
    if [ ! -r "$login" ]; then
      echo "no $login; skipping Dispatcharr (see nixarrSync.nix)" >&2
      exit 0
    fi
    { read -r username; read -r password; } < "$login"
    credentials=$(jq -n --arg username "$username" --arg password "$password" '{$username, $password}')

    # The container initialises Postgres on first start, so the API comes up well after the unit does.
    until curl -fsS -o /dev/null ${dispatcharr}/api/accounts/initialize-superuser/; do sleep 5; done
    if ! curl -fsS ${dispatcharr}/api/accounts/initialize-superuser/ | jq -e .superuser_exists >/dev/null; then
      request -H 'Content-Type: application/json' --data "$credentials" \
        ${dispatcharr}/api/accounts/initialize-superuser/ >/dev/null
    fi
    token=$(request -H 'Content-Type: application/json' --data "$credentials" ${dispatcharr}/api/accounts/token/ | jq -r .access)
    api() { # <method> <path> [curl args...]
      local method=$1 path=$2
      shift 2
      request -X "$method" -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
        "${dispatcharr}/api$path" "$@"
    }

    server=$(< ${secret "iptv_url"})
    provider=$(jq -n --arg server "''${server%/}" --rawfile username ${secret "iptv_username"} \
      --rawfile password ${secret "iptv_password"} \
      '{server: $server, username: ($username | rtrimstr("\n")), password: ($password | rtrimstr("\n"))}')

    # ensure <path> <json settings> <json extra on create>: create the "iptv" entry, or bring back settings that
    # drifted. Prints its id. Passwords are write-only, so one is resent only when something else changed.
    ensure() {
      local existing
      existing=$(api GET "$1" | jq -c 'first(.[] | select(.name == "iptv")) // empty')
      if [ -z "$existing" ]; then
        jq -n --argjson settings "$2" --argjson extra "$3" '$settings + $extra + {name: "iptv"}' \
          | api POST "$1" --data @- | jq .id
      else
        if ! jq -e --argjson settings "$2" '. as $current | $settings | to_entries | all(.value == $current[.key])' \
            <<< "$existing" >/dev/null; then
          jq -n --argjson settings "$2" --argjson extra "$3" '$settings + ($extra | {password} | del(.[] | nulls))' \
            | api PATCH "$1$(jq .id <<< "$existing")/" --data @- >/dev/null
        fi
        jq .id <<< "$existing"
      fi
    }

    # The guide first: auto-created channels take theirs from guide data loaded before the M3U refresh. Daily:
    # it's the provider's full guide, and only the 24/7 networks use it.
    ensure /epg/sources/ "$(jq -c '{source_type: "xmltv", is_active: true, refresh_interval: 24,
      url: "\(.server)/xmltv.php?username=\(.username | @uri)&password=\(.password | @uri)"}' <<< "$provider")" '{}' >/dev/null

    # Hourly: a game slot's channel takes the name of what's on it (Dispatcharr renames it on refresh), and
    # channels without guide data list their name as the programme. Creating an Xtream account fetches its
    # groups; new ones stay off until they match `sports`.
    account=$(ensure /m3u/accounts/ \
      "$(jq -c '{server_url: .server, username, is_active: true, max_streams: ${toString maxStreams}, refresh_interval: 1}' <<< "$provider")" \
      "$(jq -c '{account_type: "XC", password, auto_enable_new_groups_live: false, enable_vod: false}' <<< "$provider")")

    # Sports groups on, with channels created automatically, numbered from 1, 1001, 2001... in group-id order
    # so a group's numbers survive the provider adding groups. Everything else off. The provider heads each group
    # with "###### NAME ######" entries, which would become channels.
    # The provider's ~800 groups overflow a command-line argument, so JSON goes through stdin.
    current=$(api GET "/m3u/accounts/$account/" | jq '.channel_groups | sort_by(.channel_group)
      | map({channel_group, enabled, auto_channel_sync, auto_sync_channel_start, custom_properties: (.custom_properties // {})})')
    desired=$({ api GET /channels/groups/; printf '%s\n' "$current"; } | jq -s --arg sports '${sports}' '
      (.[0] | map({key: (.id | tostring), value: .name}) | from_entries) as $names
      | .[1] | map(.wanted = ($names[.channel_group | tostring] // "" | test($sports; "i")))
      | (map(select(.wanted)) | to_entries | map({key: (.value.channel_group | tostring), value: (1 + .key * 1000)})
         | from_entries) as $starts
      | map({channel_group, enabled: .wanted, auto_channel_sync: .wanted,
             auto_sync_channel_start: ($starts[.channel_group | tostring] // .auto_sync_channel_start),
             custom_properties: (.custom_properties + if .wanted then {name_match_exclude_regex: "^#"} else {} end)})')
    if ! printf '%s\n' "$current" "$desired" | jq -se '.[0] == .[1]' >/dev/null; then
      jq '{group_settings: map(with_entries(select(.value != null)))}' <<< "$desired" | api PATCH "/m3u/accounts/$account/group-settings/" --data @- >/dev/null
      api POST "/m3u/refresh/$account/" >/dev/null
    fi

    hdhr=${dispatcharr}/hdhr
    # The refresh runs in the background; give it ten minutes to create the channels.
    for _ in $(seq 120); do
      [ "$(request $hdhr/lineup.json | jq length)" -gt 0 ] && break
      sleep 5
    done
    numbers=$(request $hdhr/lineup.json | jq -c 'map(.GuideNumber)')
    if [ "$numbers" = "[]" ]; then
      echo "Dispatcharr has no channels: check the account at :${toString port} (provider login, sports groups)" >&2
      exit 1
    fi

    plex() { # <method> <path> [curl args...]
      local method=$1 path=$2
      shift 2
      request -X "$method" -H "X-Plex-Token: $(< ${secret "plex_token"})" -H 'Accept: application/json' \
        "http://127.0.0.1:32400$path" "$@"
    }
    device_id=$(request $hdhr/discover.json | jq -r .DeviceID)
    find_dvr() {
      plex GET /livetv/dvrs | jq -c --arg id "$device_id" \
        'first(.MediaContainer.Dvr[]? | select(any(.Device[]?; .uuid | endswith($id)))) // empty'
    }
    dvr=$(find_dvr)
    if [ -z "$dvr" ]; then
      plex POST /media/grabbers/devices -G --data-urlencode "uri=$hdhr" >/dev/null
      uuid=$(plex GET /media/grabbers/devices | jq -r --arg id "$device_id" \
        'first(.MediaContainer.Device[] | select(.uuid | endswith($id)) | .uuid)')
      lineup=$(jq -rn --arg guide ${dispatcharr}/output/epg '"lineup://tv.plex.providers.epg.xmltv/\($guide | @uri)#Dispatcharr"')
      plex POST /livetv/dvrs -G --data-urlencode "device=$uuid" --data-urlencode "lineup=$lineup" \
        --data-urlencode lineupTitle=Dispatcharr --data-urlencode country=usa --data-urlencode language=eng >/dev/null
      dvr=$(find_dvr)
    fi
    device_key=$(jq -r --arg id "$device_id" '.Device[] | select(.uuid | endswith($id)) | .key' <<< "$dvr")

    # Enable every Dispatcharr channel. Its guide ids are the channel numbers, so each maps to itself. Plex reads
    # the tuner's lineup live; its channel scan is for antenna and cable tuners (here: 500 "Unknown source").
    channelmap=$(jq -r '["channelsEnabled=\(join(",") | @uri)"]
      + map("channelMappingByKey%5B\(@uri)%5D=\(@uri)&channelMapping%5B\(@uri)%5D=\(@uri)") | join("&")' <<< "$numbers")
    plex PUT "/media/grabbers/devices/$device_key/channelmap?$channelmap" >/dev/null
    plex POST "/livetv/dvrs/$(jq -r .key <<< "$dvr")/reloadGuide" >/dev/null
  '';
in
{
  sops.secrets = lib.genAttrs secrets (_: { });

  # The container's processes run as UID 1000 and must enter /data (at 0700 it exits at startup, silently).
  # Postgres keeps its own directory inside at 0700.
  systemd.tmpfiles.rules = [ "d ${config.nixarr.stateDir}/dispatcharr 0755 root root -" ];

  virtualisation.oci-containers.containers.dispatcharr = {
    image = "ghcr.io/dispatcharr/dispatcharr:latest";
    pull = "always";
    # Streams pass through untranscoded; Plex transcodes for each client.
    environment = {
      DISPATCHARR_ENV = "aio";
      REDIS_HOST = "localhost";
      CELERY_BROKER_URL = "redis://localhost:6379/0";
    };
    ports = [ "${toString port}:${toString port}" ];
    volumes = [ "${config.nixarr.stateDir}/dispatcharr:/data" ];
  };

  systemd.services.dispatcharr-sync = {
    description = "Configure Dispatcharr's sports channels and their Plex tuner";
    after = [
      "docker-dispatcharr.service"
      "plex.service"
      "sops-install-secrets.service"
    ];
    wants = [
      "docker-dispatcharr.service"
      "plex.service"
    ];
    # Hourly, half an hour apart from Dispatcharr's own refreshes on average: hands Plex the renamed and added
    # channels and reloads its guide.
    startAt = "hourly";
    path = with pkgs; [
      curl
      jq
    ];
    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "20min";
    };
    inherit script;
  };
  # Also shortly after boot or a rebuild, from the timer: started directly, the first run (which waits out
  # Dispatcharr's database setup) would hold up the rebuild.
  systemd.timers.dispatcharr-sync.timerConfig.OnActiveSec = "2min";
}
