{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.var.homelab)
    thoth
    rama
    pihole
    piholePort
    traefik
    ;
  yaml = pkgs.formats.yaml { };
  piholeWeb = "http://${pihole}:${toString piholePort}";

  # Shared by gatus (status checks) and glance (dashboard links). Icons are glance's: "sh:" is selfh.st/icons, "di:" is
  # dashboardicons.com, both in full color, unlike "si:".
  thothServices = [
    {
      name = "Open WebUI";
      icon = "sh:open-webui";
      url = "http://${thoth}:3000";
    }
    {
      name = "Crafty Controller";
      icon = "sh:crafty-controller";
      url = "https://${thoth}:8443";
      insecure = true; # self-signed cert
    }
    {
      name = "Gatus";
      icon = "sh:gatus";
      url = "http://${thoth}:8081";
    }
  ];

  # rama's Plex and nixarr stack (system/nixarr.nix). The arr /ping endpoints answer without a login.
  mediaServices =
    let
      onRama = name: icon: port: check: {
        inherit name;
        icon = "sh:${icon}";
        url = "http://${rama}:${toString port}";
        check = "http://${rama}:${toString port}${check}";
      };
    in
    [
      {
        name = "Plex";
        icon = "sh:plex";
        url = "http://${rama}:32400/web";
        check = "http://${rama}:32400/identity";
      }
      (onRama "Seerr" "seerr" 5055 "/api/v1/status")
      (onRama "Sonarr" "sonarr" 8989 "/ping")
      (onRama "Radarr" "radarr" 7878 "/ping")
      (onRama "Lidarr" "lidarr" 8686 "/ping")
      (onRama "Prowlarr" "prowlarr" 9696 "/ping")
      (onRama "Bazarr" "bazarr" 6767 "/")
      (onRama "qui (qBittorrent)" "qui" 5252 "/")
      (onRama "Audiobookshelf" "audiobookshelf" 9292 "/healthcheck")
      (onRama "Shelfmark" "shelfmark" 8084 "/api/health")
      (onRama "Grimmory" "grimmory" 6060 "/")
    ];

  dnsCheck = {
    query-name = "example.com";
    query-type = "A";
  };
  connected = [ "[CONNECTED] == true" ];
  ok = [ "[STATUS] == 200" ];
  httpChecks =
    group:
    map (service: {
      inherit (service) name;
      inherit group;
      url = service.check or service.url;
      client.insecure = service.insecure or false;
      conditions = ok;
    });

  dnsChecks = prefix: host: [
    {
      name = "${prefix}Pi-hole web";
      group = "dns";
      url = "http://${host}:${toString piholePort}/admin/";
      conditions = ok;
    }
    {
      name = "${prefix}Pi-hole DNS";
      group = "dns";
      url = host;
      dns = dnsCheck;
      conditions = [ "[DNS_RCODE] == NOERROR" ];
    }
    {
      # Requires unbound to listen on the LAN, not just 127.0.0.1.
      name = "${prefix}Unbound";
      group = "dns";
      url = "${host}:5335";
      dns = dnsCheck;
      conditions = [ "[DNS_RCODE] == NOERROR" ];
    }
  ];

  gatusConfig = yaml.generate "gatus.yaml" {
    storage = {
      type = "sqlite";
      path = "/data/data.db";
    };
    endpoints =
      httpChecks "thoth" thothServices
      ++ httpChecks "media" mediaServices
      ++ dnsChecks "" pihole
      ++ dnsChecks "rama " rama
      ++ [
        {
          name = "SSH";
          group = "thoth";
          url = "tcp://${thoth}:22";
          conditions = connected;
        }
        {
          name = "Traefik";
          group = "traefik";
          url = "tcp://${traefik}:443";
          conditions = connected;
        }
      ]
      ++
        map
          (domain: {
            name = domain;
            group = "traefik";
            url = "https://${domain}";
            conditions = ok ++ [ "[CERTIFICATE_EXPIRATION] > 168h" ];
          })
          [
            "webui.jssp.io"
            "booklore.jssp.io"
          ];
  };

  # Glance takes colors as "H S L".
  hsl =
    hex:
    let
      channel = offset: lib.fromHexString (builtins.substring offset 2 hex) / 255.0;
      red = channel 0;
      green = channel 2;
      blue = channel 4;
      max = lib.max red (lib.max green blue);
      min = lib.min red (lib.min green blue);
      delta = max - min;
      lightness = (max + min) / 2;
      saturation =
        if delta == 0 then 0 else delta / (if lightness > 0.5 then 2 - max - min else max + min);
      sector =
        if delta == 0 then
          0
        else if max == red then
          (green - blue) / delta
        else if max == green then
          (blue - red) / delta + 2
        else
          (red - green) / delta + 4;
      hue = 60 * (if sector < 0 then sector + 6 else sector);
      round = number: toString (builtins.floor (number + 0.5));
    in
    "${round hue} ${round (saturation * 100)} ${round (lightness * 100)}";

  glanceTheme = theme: {
    light = theme.polarity == "light";
    background-color = hsl theme.palette.base00;
    primary-color = hsl theme.palette.base0B;
    positive-color = hsl theme.palette.base0B;
    negative-color = hsl theme.palette.base08;
  };

  # Links only; the services on rama and the pis aren't checked by gatus.
  linkedServices = thothServices ++ [
    {
      name = "Pi-hole (rama)";
      icon = "sh:pi-hole";
      url = "http://${rama}:8089/admin/";
    }
    {
      name = "Pi-hole (pi)";
      icon = "sh:pi-hole";
      url = "${piholeWeb}/admin/";
    }
    {
      name = "Traefik";
      icon = "sh:traefik";
      url = "http://${traefik}:8080/dashboard/";
    }
  ];

  # No icon set has LearnHarness, so this is its own.
  learnharnessIcon = "https://cdn.jsdelivr.net/gh/amosblomqvist/learnharness@v0.9.3/app/icon.svg";

  # By container name; one missing here gets glance's plain Docker icon.
  containerIcons = lib.mapAttrs (_: icon: { inherit icon; });

  monitor = title: services: {
    type = "monitor";
    inherit title;
    cache = "1m";
    sites = map (service: {
      title = service.name;
      inherit (service) url icon;
      check-url = service.check or service.url;
      allow-insecure = service.insecure or false;
    }) services;
  };

  # The Media page reads rama's Prometheus and media-status (system/mediaStatus.nix opens both ports).
  prometheus = "http://${rama}:9090/api/v1";
  kinds = [
    {
      kind = "movie";
      one = "Movie";
      library = "Movies";
    }
    {
      kind = "tv";
      one = "TV";
      library = "TV episodes";
    }
    {
      kind = "music";
      one = "Music";
      library = "Tracks";
    }
    {
      kind = "audiobook";
      one = "Audiobook";
      library = "Audiobooks";
    }
    {
      kind = "podcast";
      one = "Podcast";
      library = "Podcast episodes";
    }
    {
      kind = "ebook";
      one = "Ebook";
      library = "Ebooks";
    }
  ];
  # One Prometheus query per widget: each series gets a key the template looks up, where $1 is its kind ("$1:items"
  # gives "movie:items"). Not ''${1}: glance reads that as an environment variable.
  tagged = key: expr: ''label_replace(${expr}, "key", "${key}", "kind", "(.*)")'';
  result = key: ''$.JSON.Get "data.result.#(metric.key==\"${key}\")"'';
  promWidget = title: cache: query: template: {
    type = "custom-api";
    inherit title cache template;
    url = "${prometheus}/query";
    parameters = { inherit query; };
  };

  requestsWidget = {
    type = "custom-api";
    title = "Requests";
    cache = "1m";
    url = "http://${rama}:9097/status.json";
    template = ''
      {{ $requests := .JSON.Array "requests" }}
      {{ if eq (len $requests) 0 }}
      <p class="color-subdue">Nothing in flight</p>
      {{ else }}
      <ul class="list list-gap-14 collapsible-container" data-collapse-after="8">
        {{ range $requests }}
        {{ $state := .String "state" }}{{ $kind := .String "kind" }}{{ $eta := .Int "eta" }}
        <li>
          <div class="flex justify-between items-center gap-10">
            <span class="color-highlight text-truncate">{{ .String "title" }}</span>
            <span class="size-h6 shrink-0 {{ if eq $state "failed" }}color-negative{{ else if eq $state "downloading" }}color-primary{{ else }}color-subdue{{ end }}">{{ $state }}</span>
          </div>
          <ul class="list-horizontal-text size-h6 color-subdue">
            <li>${
              lib.concatMapStringsSep "{{ else }}" (kind: ''{{ if eq $kind "${kind.kind}" }}${kind.one}'') kinds
            }${lib.concatMapStrings (_: "{{ end }}") kinds}</li>
            {{ if ne (.String "progress") "" }}<li>{{ mul (.Float "progress") 100 | toInt }}%</li>{{ end }}
            {{ if ge $eta 3600 }}<li>~{{ div $eta 3600 }}h left</li>{{ else if gt $eta 0 }}<li>~{{ add (div $eta 60) 1 }}m left</li>{{ end }}
            {{ with .String "detail" }}<li class="text-truncate">{{ . }}</li>{{ end }}
          </ul>
          {{ if and (ne (.String "progress") "") (ne $state "failed") }}
          <div class="progress-bar margin-top-5"><div class="progress-value" style="--percent: {{ mul (.Float "progress") 100 | toInt }}"></div></div>
          {{ end }}
        </li>
        {{ end }}
      </ul>
      {{ end }}
      {{ with .JSON.Int "wanted.music" }}<p class="size-h6 color-subdue margin-top-10">{{ formatNumber . }} albums wanted in Lidarr</p>{{ end }}
      {{ range .JSON.Array "errors" }}<p class="size-h6 color-negative margin-top-5">{{ .String "" }}</p>{{ end }}
    '';
  };

  libraryWidget =
    promWidget "Library" "5m"
      (lib.concatStringsSep " or " [
        (tagged "$1:items" "media:library_items")
        (tagged "$1:gb" "media:library_bytes / 1e9")
        (tagged "$1:week" "media:library_items - media:library_items offset 7d")
        ''label_replace(node_filesystem_avail_bytes{mountpoint="/data/media"} / 1e12, "key", "free", "", "")''
      ])
      ''
        <ul class="list list-gap-10">
          ${lib.concatMapStrings (kind: ''
            {{ $items := ${result "${kind.kind}:items"} }}{{ $week := ${result "${kind.kind}:week"} }}
            {{ if $items.Exists "value" }}
            <li class="flex justify-between items-center gap-10">
              <div class="min-width-0">
                <div class="color-highlight">${kind.library}</div>
                <ul class="list-horizontal-text size-h6 color-subdue">
                  <li>{{ printf "%.0f" ((${result "${kind.kind}:gb"}).Float "value.1") }} GB</li>
                  {{ $delta := $week.Float "value.1" | toInt }}{{ if gt $delta 0 }}<li class="color-positive">+{{ formatNumber $delta }} this week</li>{{ end }}
                </ul>
              </div>
              <div class="size-h3 color-highlight">{{ $items.Float "value.1" | toInt | formatNumber }}</div>
            </li>
            {{ end }}
          '') kinds}
        </ul>
        {{ $free := ${result "free"} }}
        {{ if $free.Exists "value" }}<p class="size-h6 color-subdue margin-top-10">{{ printf "%.1f" ($free.Float "value.1") }} TB free on the tank</p>{{ end }}
      '';

  downloadsWidget =
    promWidget "Downloads" "1m"
      (lib.concatMapStringsSep " or " (stat: tagged stat.key stat.expr) [
        {
          key = "torrents";
          expr = ''sum(qbittorrent_torrent_states{name=~"downloading|stalledDL|metaDL|forcedDL|queuedDL|checkingDL"})'';
        }
        {
          key = "torrent_speed";
          expr = "sum(qbittorrent_global_download_speed_bytes) / 1e6";
        }
        {
          key = "usenet";
          expr = "sum(sabnzbd_queue_length)";
        }
        {
          key = "usenet_speed";
          expr = "sum(sabnzbd_speed_bps) / 1e6";
        }
        {
          key = "handshake";
          expr = "time() - max(wireguard_latest_handshake_seconds)";
        }
      ])
      ''
        <ul class="list list-gap-10">
          ${lib.concatMapStrings
            (row: ''
              {{ $count := ${result row.count} }}
              <li class="flex justify-between items-center">
                <span class="color-highlight">${row.name}</span>
                {{ if $count.Exists "value" }}
                <span class="size-h6 color-subdue">{{ $count.Int "value.1" }} ${row.unit} · {{ printf "%.1f" ((${result row.speed}).Float "value.1") }} MB/s</span>
                {{ else }}<span class="size-h6 color-negative">no data</span>{{ end }}
              </li>
            '')
            [
              {
                name = "Torrents";
                count = "torrents";
                speed = "torrent_speed";
                unit = "active";
              }
              {
                name = "Usenet";
                count = "usenet";
                speed = "usenet_speed";
                unit = "queued";
              }
            ]
          }
          {{ $handshake := ${result "handshake"} }}
          <li class="flex justify-between items-center">
            <span class="color-highlight">VPN handshake</span>
            {{ if $handshake.Exists "value" }}
            {{ $age := $handshake.Float "value.1" | toInt }}
            <span class="size-h6 {{ if gt $age 300 }}color-negative{{ else }}color-subdue{{ end }}">{{ if ge $age 120 }}{{ div $age 60 }}m{{ else }}{{ $age }}s{{ end }} ago</span>
            {{ else }}<span class="size-h6 color-negative">no data</span>{{ end }}
          </li>
        </ul>
      '';

  # Firing alerts from the rules in system/mediaStatus.nix.
  problemsWidget = {
    type = "custom-api";
    title = "Problems";
    cache = "1m";
    url = "${prometheus}/alerts";
    template = ''
      {{ $firing := .JSON.Array "data.alerts.#(state==\"firing\")#" }}
      {{ if eq (len $firing) 0 }}
      <p class="color-positive">All clear</p>
      {{ else }}
      <ul class="list list-gap-10">
        {{ range $firing }}<li class="color-negative">{{ .String "annotations.summary" }}</li>{{ end }}
      </ul>
      {{ end }}
    '';
  };

  glanceConfig = yaml.generate "glance.yml" {
    # Defaults to thoth's theme; each browser can pick any repo theme in glance's theme picker (kept in a cookie).
    theme = glanceTheme config.lib.themes.${config.var.theme} // {
      presets = lib.mapAttrs (_: glanceTheme) config.lib.themes;
    };
    # Glance fades icons and mutes their color until hovered.
    document.head = ''
      <style>
        :is(.monitor-site-icon, .docker-container-icon, .bookmarks-icon):not(.flat-icon) { filter: none; opacity: 1; }
        div.bookmarks-icon-container { opacity: 1; }
      </style>
    '';
    pages = [
      {
        name = "Home";
        columns = [
          {
            size = "small";
            widgets = [
              {
                type = "bookmarks";
                groups = [
                  {
                    links = [
                      {
                        title = "GitHub";
                        icon = "auto-invert sh:github"; # Black, so inverted on dark themes.
                        url = "https://github.com";
                      }
                      {
                        title = "Proton Mail";
                        icon = "sh:proton-mail";
                        url = "https://mail.proton.me";
                      }
                      {
                        title = "Proton Drive";
                        icon = "sh:proton-drive";
                        url = "https://drive.proton.me";
                      }
                      {
                        # Not in linkedServices: glance checks those, and thoth can't resolve tailnet names.
                        title = "LearnHarness";
                        icon = learnharnessIcon;
                        url = "https://rama.tail33a475.ts.net";
                      }
                    ];
                  }
                ];
              }
              { type = "calendar"; }
              {
                type = "server-stats";
                servers = [
                  {
                    type = "local";
                    name = "thoth";
                    hide-mountpoints-by-default = true;
                    mountpoints."/" = {
                      name = "root";
                      hide = false;
                    };
                  }
                  {
                    type = "remote";
                    name = "rama";
                    url = "http://${rama}:27973";
                  }
                ];
              }
              {
                type = "dns-stats";
                title = "Pi-hole (rama)";
                service = "pihole-v6";
                url = "http://${rama}:8089";
              }
            ];
          }
          {
            size = "full";
            widgets = [
              (monitor "Services" linkedServices)
              {
                type = "docker-containers";
                title = "thoth containers";
                containers = containerIcons {
                  crafty = "sh:crafty-controller";
                  gatus = "sh:gatus";
                  glance = "sh:glance";
                  open-webui = "sh:open-webui";
                };
              }
              {
                # Served by containers/glance-remote.nix.
                type = "docker-containers";
                title = "rama containers";
                sock-path = "tcp://${rama}:2375";
                containers = containerIcons {
                  dispatcharr = "di:dispatcharr";
                  docker-socket-proxy = "sh:docker";
                  glance-agent = "sh:glance";
                  grimmory = "sh:grimmory";
                  grimmory-mariadb = "sh:mariadb";
                  learnharness = learnharnessIcon;
                  pihole = "sh:pi-hole";
                  unbound = "sh:unbound";
                };
              }
            ];
          }
          {
            size = "small";
            widgets = [
              {
                type = "rss";
                title = "Hacker News";
                limit = 15;
                feeds = [ { url = "https://news.ycombinator.com/rss"; } ];
              }
              {
                type = "rss";
                title = "Mindscape";
                limit = 10;
                feeds = [ { url = "https://rss.libsyn.com/shows/604590/destinations/5264190.xml"; } ];
              }
            ];
          }
        ];
      }
      {
        name = "Media";
        columns = [
          {
            size = "small";
            widgets = [ libraryWidget ];
          }
          {
            size = "full";
            widgets = [
              requestsWidget
              (monitor "Services" mediaServices)
            ];
          }
          {
            size = "small";
            widgets = [
              downloadsWidget
              problemsWidget
            ];
          }
        ];
      }
    ];
  };
in
{
  systemd.tmpfiles.rules = [ "d /var/lib/gatus 0750 root root -" ];

  virtualisation.oci-containers.containers = {
    gatus = {
      image = "twinproduction/gatus:latest";
      pull = "always";
      environment.TZ = config.time.timeZone;
      ports = [ "8081:8080" ];
      volumes = [
        "${gatusConfig}:/config/config.yaml:ro"
        "/var/lib/gatus:/data"
      ];
    };

    glance = {
      image = "glanceapp/glance:latest";
      pull = "always";
      environment.TZ = config.time.timeZone;
      ports = [ "8080:8080" ];
      volumes = [
        "${glanceConfig}:/app/config/glance.yml:ro"
        "/var/run/docker.sock:/var/run/docker.sock:ro"
      ];
      extraOptions = [ "--hostname=thoth" ];
    };
  };
}
