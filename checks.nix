# Lints, repo rules and regression tests for `nix flake check`. Rules about what a host must
# declare live as `assertions` in the feature that needs them; the regression tests below prove
# those assertions still catch the outage they were written for.
{
  pkgs,
  src,
  hosts,
  macs,
}:
let
  inherit (pkgs) lib;
  # hardware-configuration.nix is generated per machine, so it stays as nixos-generate-config wrote it.
  nixFiles = lib.fileset.toSource {
    root = src;
    fileset = lib.fileset.unions [
      (lib.fileset.fileFilter (file: file.hasExt "nix" && file.name != "hardware-configuration.nix") src)
      (src + "/statix.toml")
    ];
  };
  # Local: with a remote builder configured (t14), Nix would ship the whole repo over SSH for a second of linting.
  check =
    name: tools: script:
    pkgs.runCommandLocal name { nativeBuildInputs = tools; } ''
      cd ${nixFiles}
      ${script}
      touch $out
    '';
  # Adds one mango binding to d4080 and reports whether the home/mango/default.nix assertion whose
  # message contains `marker` rejects it.
  mangoAssertionFires =
    kind: binding: marker:
    lib.any
      (
        assertion:
        !assertion.assertion
        && lib.hasInfix "home/mango/default.nix" assertion.message
        && lib.hasInfix marker assertion.message
      )
      (hosts.d4080.extendModules {
        modules = [
          { home-manager.users.void.wayland.windowManager.mango.settings.${kind} = [ binding ]; }
        ];
      }).config.assertions;
in
{
  format = check "format" [ pkgs.nixfmt-rs ] "nixfmt --check $(find . -name '*.nix')";
  statix = check "statix" [ pkgs.statix ] "statix check .";
  # `_name` marks an argument kept for its position, like filterSource's `path: _type:`.
  deadnix = check "deadnix" [ pkgs.deadnix ] "deadnix --fail --no-underscore .";

  # The bar's countdown (home/noctalia.nix). Nothing else runs its scripts before a live session does.
  noctalia-timer = check "noctalia-timer" [ pkgs.luau ] ''
    cd ${src + "/dots/noctalia"}
    sed -e '/-- splice service.luau/r timer/service.luau' -e '/-- splice widget.luau/r timer/widget.luau' \
      timer-test.luau > $TMPDIR/test.luau
    luau $TMPDIR/test.luau
  '';

  # nix flake check evaluates nixosConfigurations itself but not darwinConfigurations. The .drv paths
  # force every Mac's evaluation, assertions included. Without their context: a drvPath depends on
  # every output in the closure, so the check would build and download each Mac's whole toolchain.
  macs-evaluate = pkgs.writeText "macs-evaluate" (
    toString (lib.mapAttrsToList (_: mac: builtins.unsafeDiscardStringContext mac.system.drvPath) macs)
  );

  repo-rules = check "repo-rules" [ ] ''
    fail() { echo "$1" >&2; exit 1; }

    # d4080's DP-4/DP-6 became DP-1/DP-3 after a reboot and the vertical wallpaper landed on nothing.
    # Laptop panels (eDP-1) are stable and don't match.
    if grep -rnE '\b(DP|HDMI-A|DVI-D)-[0-9]+\b' . | grep -v '^[^:]*:[0-9]*: *#'; then
      fail "Connector name: NVIDIA renumbers ports between boots. Match the monitor by model: mango model:, mmsg focusmon,model:, swaybg's 'make model serial' in var.monitors."
    fi

    # Every file, not just .nix: dots/cliamp/config.toml once held rama's address and a Plex token.
    cd ${src}
    # Comments may quote addresses (e.g. tailscale ACL snippets pasted elsewhere); code may not.
    if grep -rnI --exclude=homelab.nix '192\.168\.4\.' . | grep -v '^[^:]*:[0-9]*: *#'; then
      fail "Hardcoded LAN address: use config.var.homelab.<name> from homelab.nix (in a dotfile, pass it in through an environment variable or generate the file in Nix)."
    fi

    if grep -rnIiE 'PRIVATE KEY-{5}|sk-(ant|or)-[A-Za-z0-9_-]{20,}|(token|api_?key|secret|password) *[=:] *"[A-Za-z0-9_-]{16,}"' .; then
      fail "Secret in the repo: everything here lands world-readable in /nix/store. Put it in sops (secrets/<host>.yaml) and reference its path."
    fi

    extra=$(find hosts -mindepth 2 ! -name configuration.nix ! -name home.nix ! -name variables.nix ! -name hardware-configuration.nix)
    if [ -n "$extra" ]; then
      fail "$extra: a host directory holds only configuration.nix, home.nix, variables.nix and hardware-configuration.nix. Put features in system/, home/ or containers/."
    fi
  '';

  # The "tech tuesday" outage: rama resolved only through its own pihole, so the weekly restart
  # couldn't pull pihole's image. Rebuild that config and require the pihole assertion to fire.
  pihole-dns-fallback =
    let
      fires =
        servers:
        lib.any (assertion: !assertion.assertion && lib.hasPrefix "containers/pihole.nix" assertion.message)
          (hosts.rama.extendModules {
            modules = [ { networking.networkmanager.insertNameservers = lib.mkForce servers; } ];
          }).config.assertions;
    in
    assert lib.assertMsg (lib.all fires [
      [ "127.0.0.1" ]
      [ "127.0.0.53" ]
      [
        "127.0.0.1"
        "::1"
      ]
    ]) "containers/pihole.nix no longer catches a host that resolves only through itself.";
    pkgs.emptyFile;

  # The Proton Drive outage: home-manager's rclone `secrets` stored the base32 OTP seed unobscured,
  # so the mount never started. Put it back there and require the assertion to fire.
  protondrive-obscured-secrets =
    assert lib.assertMsg (lib.any
      (assertion: !assertion.assertion && lib.hasInfix "home/protondrive.nix" assertion.message)
      (hosts.d4080.extendModules {
        modules = [
          {
            home-manager.users.void.programs.rclone.remotes.protondrive.secrets.otp_secret_key =
              "/run/secrets/x";
          }
        ];
      }).config.assertions
    ) "home/protondrive.nix no longer catches password fields passed through programs.rclone secrets.";
    pkgs.emptyFile;

  # The d4080 power cycle: a press binding for `systemctl suspend` repeated while held, the repeat
  # fired again on resume, and the second suspend mid-wake hung the NVIDIA display. Put it back
  # and require home/mango/default.nix's assertion to fire.
  # bindn doesn't repeat, so only the sleep rule can fire here.
  mango-sleep-on-release =
    assert lib.assertMsg (mangoAssertionFires "bindn" "SUPER+ALT,h,spawn,systemctl suspend"
      "bindr"
    ) "home/mango/default.nix no longer catches a sleep command on a press binding.";
    pkgs.emptyFile;

  # The m4pro crash: mango came from its flake with plain nixpkgs' libinput 1.33.0, which aborted it on
  # a touchpad palm, while the host's own libinput was fine. Put that package back and require the
  # system/mango.nix assertion to fire.
  mango-host-libinput =
    assert lib.assertMsg (lib.any
      (assertion: !assertion.assertion && lib.hasPrefix "system/mango.nix" assertion.message)
      (hosts.m4pro.extendModules {
        modules = [
          (
            { inputs, lib, ... }:
            {
              programs.mango.package = lib.mkForce inputs.mangowm.packages.aarch64-linux.mango;
            }
          )
        ];
      }).config.assertions
    ) "system/mango.nix no longer catches a mango that links another libinput than its host's.";
    pkgs.emptyFile;

  # Key repeat (200ms, then 70/s): a held SUPER+q closed window after window.
  mango-bindings-no-repeat =
    assert lib.assertMsg (mangoAssertionFires "bind" "SUPER,q,killclient,"
      "repeat while held"
    ) "home/mango/default.nix no longer catches a non-repeatable action on a repeating binding.";
    pkgs.emptyFile;

  # The caffeine hangs on t14: stock wlinhibit spins at 100% CPU once its compositor exits, and its
  # SIGTERM handler calls into libwayland. Against a headless sway (mango needs a GPU), the patched
  # build from system/mango.nix must exit both ways, and stock must still fail, so the test can't
  # pass vacuously and says when upstream makes the patch obsolete.
  wlinhibit-exits =
    pkgs.runCommand "wlinhibit-exits" { nativeBuildInputs = [ pkgs.sway-unwrapped ]; }
      ''
        export XDG_RUNTIME_DIR=$TMPDIR HOME=$TMPDIR WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1
        # Appends the inhibitor's fate to $result: "exited" within 5 seconds, or "hung" if it had to be
        # killed. No $(...) anywhere: a subshell can't `wait` for its parent's children.
        fate() {
          (sleep 5; kill -9 "$inhibitor" 2>/dev/null) &
          status=0
          wait "$inhibitor" || status=$?
          if [ "$status" -eq 137 ]; then result="$result hung"; else result="$result exited"; fi
        }
        start() {
          rm -f "$XDG_RUNTIME_DIR"/wayland-*
          sway -c /dev/null &
          compositor=$!
          for _ in $(seq 100); do [ -S "$XDG_RUNTIME_DIR/wayland-1" ] && break; sleep 0.1; done
          WAYLAND_DISPLAY=wayland-1 "$1" &
          inhibitor=$!
          sleep 1
          kill -0 "$inhibitor" || { echo "$1 didn't start against sway" >&2; exit 1; }
        }
        # Sets $result to "<after compositor exits> <after SIGTERM>".
        run() {
          result=""
          start "$1"; kill "$compositor"; wait "$compositor" || true; fate
          start "$1"; kill -TERM "$inhibitor"; fate; kill "$compositor"; wait "$compositor" || true
        }

        run ${lib.getExe' hosts.t14.pkgs.wlinhibit "wlinhibit"}
        patched=$result
        run ${lib.getExe' pkgs.wlinhibit "wlinhibit"}
        stock=$result
        [ "$patched" = " exited exited" ] || { echo "patched wlinhibit: $patched (compositor exit, SIGTERM); see packages/wlinhibit-exit-on-disconnect.patch" >&2; exit 1; }
        [ "$stock" != " exited exited" ] || { echo "stock wlinhibit now exits on its own: drop packages/wlinhibit-exit-on-disconnect.patch" >&2; exit 1; }
        touch $out
      '';

  # The glance outage: containers reach each other through the host's address, and that traffic
  # goes through the NixOS firewall even though LAN traffic to the same ports doesn't. On every host,
  # each published container port must be open.
  published-ports-open =
    let
      inherit (import ./ports.nix { inherit lib; }) publishedPort;
      isOpen =
        firewall: port:
        let
          protocol = lib.toUpper port.protocol;
        in
        lib.any (open: open.from <= port.from && port.to <= open.to) (
          firewall."allowed${protocol}PortRanges"
          ++ map (number: {
            from = number;
            to = number;
          }) firewall."allowed${protocol}Ports"
        );
      closed = lib.concatLists (
        lib.mapAttrsToList (
          hostName: host:
          lib.concatMap (
            container:
            map (spec: "${hostName}: ${spec}") (
              lib.filter (
                spec:
                lib.any (port: !port.hostOnly && !isOpen host.config.networking.firewall port) (publishedPort spec)
              ) container.ports
            )
          ) (lib.attrValues host.config.virtualisation.oci-containers.containers)
        ) hosts
      );
    in
    assert lib.assertMsg (closed == [ ])
      "Published container ports closed in the firewall, so other containers can't reach them: ${lib.concatStringsSep ", " closed}";
    pkgs.emptyFile;

  port-parser =
    let
      inherit (import ./ports.nix { inherit lib; }) publishedPort;
      port = protocol: from: to: hostOnly: [
        {
          inherit
            protocol
            from
            to
            hostOnly
            ;
        }
      ];
      failures = lib.runTests {
        testPlain = {
          expr = publishedPort "3000:8080";
          expected = port "tcp" 3000 3000 false;
        };
        testUdp = {
          expr = publishedPort "53:53/udp";
          expected = port "udp" 53 53 false;
        };
        testRange = {
          expr = publishedPort "25500-25600:25500-25600";
          expected = port "tcp" 25500 25600 false;
        };
        testAddress = {
          expr = publishedPort "192.168.1.2:8089:80/tcp";
          expected = port "tcp" 8089 8089 false;
        };
        testLoopback = {
          expr = publishedPort "127.0.0.1:2375:2375";
          expected = port "tcp" 2375 2375 true;
        };
        testLocalhost = {
          expr = publishedPort "localhost:2375:2375";
          expected = port "tcp" 2375 2375 true;
        };
        testIpv6 = {
          expr = publishedPort "[::]:53:53/udp";
          expected = port "udp" 53 53 false;
        };
        testIpv6Loopback = {
          expr = publishedPort "[::1]:8080:80";
          expected = port "tcp" 8080 8080 true;
        };
        testRandomHostPort = {
          expr = publishedPort "0.0.0.0::80";
          expected = [ ];
        };
        testContainerOnly = {
          expr = publishedPort "8080";
          expected = [ ];
        };
      };
    in
    assert lib.assertMsg (failures == [ ]) "ports.nix publishedPort: ${builtins.toJSON failures}";
    pkgs.emptyFile;

  # The script's own asserts run on every start; with no input it audits nothing and exits 0.
  ebook-audit = pkgs.runCommandLocal "ebook-audit" { } ''
    ${lib.getExe (pkgs.callPackage ./packages/ebook-audit.nix { })} < /dev/null
    touch $out
  '';

  # system/mediaStatus.jq on one response of each shape the apps send: finished, declined and available requests
  # drop out, a Shelfmark request with a live task shows once, and progress and ETA come out as numbers.
  media-status-normalise =
    let
      now = 1797600000;
      input = {
        inherit now;
        seerr = [
          {
            status = 1;
            type = "movie";
            title = "Awaiting approval";
            media.status = 2;
          }
          {
            status = 2;
            type = "movie";
            title = "Downloading";
            media = {
              status = 3;
              downloadStatus = [
                {
                  size = 1000;
                  sizeLeft = 250;
                  estimatedCompletionTime = "2026-12-18T13:50:00.000Z"; # now + 30 minutes
                }
              ];
            };
          }
          {
            status = 2;
            type = "tv";
            title = "Searching";
            seasons = [
              { seasonNumber = 1; }
              { seasonNumber = 2; }
            ];
            media.status = 3;
          }
          {
            status = 5;
            type = "movie";
            title = "Completed";
            media.status = 5;
          }
          {
            status = 3;
            type = "movie";
            title = "Declined";
            media.status = 1;
          }
          {
            status = 2;
            type = "movie";
            title = "Already available";
            media.status = 5;
          }
        ];
        lidarr = {
          wanted = 54;
          queue = [
            {
              artist.artistName = "Artist";
              album.title = "Importing";
              status = "completed";
              trackedDownloadState = "importPending";
              size = 200;
              sizeleft = 0;
            }
            {
              artist.artistName = "Artist";
              album.title = "Blocked";
              status = "completed";
              trackedDownloadStatus = "warning";
              trackedDownloadState = "importBlocked";
              size = 200;
              sizeleft = 0;
              statusMessages = [ { messages = [ "No files found are eligible for import" ]; } ];
            }
          ];
        };
        shelfmark = {
          status = {
            downloading.a = {
              title = "Live";
              author = "Writer";
              content_type = "book (fiction)";
              status = "downloading";
              progress = 40;
              request_id = 10;
            };
            complete.b = {
              title = "Done";
              status = "complete";
              request_id = 13;
            };
          };
          requests = [
            {
              id = 10;
              status = "fulfilled";
              delivery_state = "downloading";
              content_type = "ebook";
              book_data.title = "Live";
            }
            {
              id = 11;
              status = "pending";
              delivery_state = "none";
              content_type = "audiobook";
              book_data.title = "Wanted";
            }
            {
              id = 12;
              status = "fulfilled";
              delivery_state = "error";
              content_type = "ebook";
              book_data.title = "Failed";
              last_failure_reason = "Retrying after a 10-minute cooldown";
            }
            {
              id = 13;
              status = "fulfilled";
              delivery_state = "complete";
              content_type = "ebook";
              book_data.title = "Done";
            }
            {
              id = 14;
              status = "rejected";
              delivery_state = "none";
              content_type = "ebook";
              book_data.title = "Rejected";
            }
          ];
        };
        podcasts = [
          {
            currentDownload = {
              podcastTitle = "Show";
              episodeDisplayTitle = "Episode 2";
            };
            queue = [ ];
          }
        ];
        errors = [ ];
      };
      # [kind, state, title, percent, eta seconds, detail]
      expected = builtins.toJSON {
        updated = now;
        wanted.music = 54;
        requests = [
          [
            "ebook"
            "downloading"
            "Live — Writer"
            40
            null
            null
          ]
          [
            "movie"
            "downloading"
            "Downloading"
            75
            1800
            null
          ]
          [
            "podcast"
            "downloading"
            "Show — Episode 2"
            null
            null
            null
          ]
          [
            "music"
            "importing"
            "Artist — Importing"
            100
            null
            null
          ]
          [
            "tv"
            "searching"
            "Searching"
            null
            null
            "Season 1, 2"
          ]
          [
            "audiobook"
            "pending"
            "Wanted"
            null
            null
            null
          ]
          [
            "movie"
            "pending"
            "Awaiting approval"
            null
            null
            null
          ]
          [
            "ebook"
            "failed"
            "Failed"
            null
            null
            "Retrying after a 10-minute cooldown"
          ]
          [
            "music"
            "failed"
            "Artist — Blocked"
            100
            null
            "No files found are eligible for import"
          ]
        ];
      };
    in
    pkgs.runCommandLocal "media-status-normalise" { nativeBuildInputs = [ pkgs.jq ]; } ''
      jq -f ${./system/mediaStatus.jq} ${pkgs.writeText "input.json" (builtins.toJSON input)} \
        | jq -cS '{updated, wanted, requests: [.requests[] | [.kind, .state, .title,
            (.progress | if . then . * 100 | round else . end), .eta, .detail]]}' > actual.json
      echo '${expected}' | jq -cS . > expected.json
      diff expected.json actual.json || { echo "system/mediaStatus.jq: output differs (expected, then actual)" >&2; exit 1; }
      touch $out
    '';

  # rama's Prometheus rules (system/mediaStatus.nix) against synthetic series: the library counts add up, and each
  # problem alert fires on its fault but not on noise (Sonarr's update notice, a healthy pool, a fresh handshake).
  media-status-rules =
    let
      series = name: values: {
        series = name;
        inherit values;
      };
      tests = builtins.toJSON {
        rule_files = [
          (pkgs.writeText "rules.yml" (lib.concatStringsSep "\n" hosts.rama.config.services.prometheus.rules))
        ];
        evaluation_interval = "1m";
        tests = [
          {
            interval = "1m";
            input_series = [
              (series ''lidarr_system_health_issues{message="Indexers unavailable",source="IndexerStatusCheck",type="warning"}'' "1x10")
              (series ''sonarr_system_health_issues{message="Sonarr v5 is in beta",source="ServerSideNotificationService",type="warning"}'' "1x10")
              (series "radarr_system_status" "1x10")
              (series "lidarr_system_status" "1x5 0x5")
              (series "radarr_movie_downloaded_total" "6x10")
              (series ''media_library_items{kind="ebook"}'' "150+1x10")
              (series ''node_zfs_zpool_state{zpool="tank",state="online"}'' "1x10")
              (series ''node_zfs_zpool_state{zpool="tank",state="degraded"}'' "0x10")
              (series "wireguard_latest_handshake_seconds" "0+60x10") # a handshake every minute
              (series "media_status_updated_seconds" "0+60x10")
            ];
            promql_expr_test = [
              {
                expr = "media:library_items";
                eval_time = "10m";
                exp_samples = [
                  {
                    labels = ''media:library_items{kind="movie"}'';
                    value = 6;
                  }
                  {
                    labels = ''media:library_items{kind="ebook"}'';
                    value = 160;
                  }
                ];
              }
            ];
            alert_rule_test =
              map
                (alertname: {
                  inherit alertname;
                  eval_time = "10m";
                  exp_alerts = [ ];
                })
                [
                  "ZpoolUnhealthy"
                  "VpnHandshake"
                  "MediaStatusStale"
                ]
              ++ [
                {
                  alertname = "ArrHealth";
                  eval_time = "10m";
                  exp_alerts = [
                    {
                      exp_labels = {
                        app = "lidarr";
                        message = "Indexers unavailable";
                        source = "IndexerStatusCheck";
                        type = "warning";
                      };
                      exp_annotations.summary = "lidarr: Indexers unavailable";
                    }
                  ];
                }
                {
                  # Down from minute 6, so not yet for 5 minutes at 10 and firing at 11.
                  alertname = "AppUnreachable";
                  eval_time = "10m";
                  exp_alerts = [ ];
                }
                {
                  alertname = "AppUnreachable";
                  eval_time = "11m";
                  exp_alerts = [
                    {
                      exp_labels.app = "lidarr";
                      exp_annotations.summary = "lidarr isn't answering its API";
                    }
                  ];
                }
              ];
          }
          {
            # The pool degrades and the VPN stops handshaking at minute 0.
            interval = "1m";
            input_series = [
              (series ''node_zfs_zpool_state{zpool="tank",state="degraded"}'' "1x10")
              (series "wireguard_latest_handshake_seconds" "0x10")
            ];
            alert_rule_test = [
              {
                alertname = "ZpoolUnhealthy";
                eval_time = "10m";
                exp_alerts = [
                  {
                    exp_labels = {
                      zpool = "tank";
                      state = "degraded";
                    };
                    exp_annotations.summary = "zpool tank is degraded";
                  }
                ];
              }
              {
                alertname = "VpnHandshake";
                eval_time = "11m";
                exp_alerts = [
                  {
                    exp_labels = { };
                    exp_annotations.summary = "no WireGuard handshake with the VPN for 11m 0s: torrents are offline";
                  }
                ];
              }
            ];
          }
        ];
      };
    in
    pkgs.runCommandLocal "media-status-rules" { } ''
      ${lib.getExe' pkgs.prometheus.cli "promtool"} test rules ${pkgs.writeText "tests.yml" tests}
      touch $out
    '';

  # packages/thea-share.nix moves the only copy of a skill, so run it on fake checkouts (thea2 missing): a new skill
  # is shared, a differing copy survives, settings are kept, and a second run changes nothing.
  thea-share =
    let
      thea-share = pkgs.callPackage ./packages/thea-share.nix {
        plugins.example = pkgs.writeTextDir "hooks/start.sh" "echo started";
        gitUser = {
          name = "Example";
          email = "example@example.com";
        };
      };
    in
    pkgs.runCommandLocal "thea-share"
      {
        nativeBuildInputs = [
          thea-share
          pkgs.git
          pkgs.jq
        ];
      }
      ''
        export HOME=$TMPDIR/home CLAUDE_CONFIG_DIR=$TMPDIR/claude
        github=$HOME/GitHub
        mkdir -p "$github"/Thea/.claude/skills/local-both "$github"/ClaudeThea/Thea2/.claude/skills/local-{both,new} "$CLAUDE_CONFIG_DIR"
        git init -q "$github/Thea"
        echo mine > "$github/ClaudeThea/Thea2/CLAUDE.local.md"
        echo first > "$github/Thea/.claude/skills/local-both/SKILL.md"
        echo second > "$github/ClaudeThea/Thea2/.claude/skills/local-both/SKILL.md"
        echo new > "$github/ClaudeThea/Thea2/.claude/skills/local-new/SKILL.md"
        echo '{"model":"opus","permissions":{"additionalDirectories":["/other"]}}' > "$CLAUDE_CONFIG_DIR/settings.json"

        contains() { [ "$(cat "$1")" = "$2" ] || { echo "thea-share: $1 should contain '$2'" >&2; exit 1; }; }
        snapshot() { (cd "$TMPDIR" && find home claude -type l -exec readlink -f {} + -o -type f -exec cksum {} + | sort); }
        share() { thea-share && bash "$github/Personal/container-setup.sh"; }

        share
        contains "$github/Thea/.claude/skills/local-new/SKILL.md" new
        contains "$github/ClaudeThea/Thea2/.claude/skills/local-new/SKILL.md" new
        contains "$github/Personal/skills/local-both/SKILL.md" first
        contains "$github/ClaudeThea/Thea2/.claude/skills/local-both/SKILL.md" second
        contains "$CLAUDE_CONFIG_DIR/skills/example/hooks/start.sh" "echo started"
        echo report > "$github/ClaudeThea/Thea2/scratch/shared/experiments/report.md"
        contains "$github/Thea/scratch/shared/experiments/report.md" report
        contains <(jq -c '[.model, (.permissions.additionalDirectories | length)]' "$CLAUDE_CONFIG_DIR/settings.json") '["opus",2]'
        [ ! -e "$github/ClaudeThea/Thea" ]
        grep -q "may create branches, commit" "$github/Thea/CLAUDE.local.md"
        contains "$github/ClaudeThea/Thea2/CLAUDE.local.md" mine
        git -C "$github/Thea" check-ignore -q CLAUDE.local.md
        contains <(GIT_CONFIG_GLOBAL=$(jq -r .env.GIT_CONFIG_GLOBAL "$CLAUDE_CONFIG_DIR/settings.json") git config --get user.email) example@example.com

        snapshot > before
        share
        snapshot | diff before - || { echo "thea-share: a second run changed something" >&2; exit 1; }
        touch $out
      '';

  # Hosts evaluate only the theme they select, so render every theme on t14. Interpolating every
  # catalog wallpaper fetches it, which catches a wrong hash before a theme uses it.
  # Rex skips a bad call in init.lua (or the whole file on a Lua syntax error) with only a warning in
  # the app, so the Lua in home/rex.nix is checked here. thea's file is the full one (keys + appearance).
  rex-config =
    let
      thea = macs.thea.config.home-manager.users.shaunakpandit;
      inherit
        (if pkgs.stdenv.hostPlatform.isDarwin then thea else hosts.thoth.config.home-manager.users.hugh)
        programs
        ;
    in
    check "rex-config" [ programs.rex.package ]
      "HOME=$TMPDIR rex config check ${
        pkgs.writeText "init.lua" thea.xdg.configFile."rex/init.lua".text
      }";

  # Activation runs a changed file's onChange hook before it starts services, and on claudebox's first boot after a
  # rebuild nothing runs yet. A hook that starts a server then takes the place of its service, as Rex's did. Runs
  # every hook of every Linux home with nothing running, and fails if a process is left behind.
  # Only hosts of the builder's own platform: another one's hooks can't run here (m4pro is ARM).
  hooks-start-nothing =
    let
      nativeHosts = lib.filterAttrs (
        _: host: host.pkgs.stdenv.hostPlatform.system == pkgs.stdenv.hostPlatform.system
      ) hosts;
      machines =
        nativeHosts
        // lib.concatMapAttrs (
          _: host: lib.mapAttrs (_: vm: vm.config) (host.config.microvm.vms or { })
        ) nativeHosts;
      hooks = lib.concatLists (
        lib.mapAttrsToList (
          name: machine:
          lib.concatMap (
            home:
            map (file: file // { inherit name; }) (
              lib.filter (file: file.onChange != "") (lib.attrValues home.home.file)
            )
          ) (lib.attrValues machine.config.home-manager.users)
        ) machines
      );
    in
    pkgs.runCommandLocal "hooks-start-nothing" { nativeBuildInputs = [ pkgs.procps ]; } ''
      export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
      run() { "$@"; }
      # Everything in the build sandbox except this shell. Not a pipe or $(...), which would list its own processes.
      leftovers() {
        pgrep -a . > "$TMPDIR/processes" || true
        grep -v "^$$ " "$TMPDIR/processes" > "$TMPDIR/leftovers"
      }
      if leftovers; then echo "hooks-start-nothing: needs the build sandbox" >&2; exit 1; fi
      ${lib.concatMapStrings (hook: ''
        (
          ${hook.onChange}
        ) > /dev/null 2>&1 || true
        sleep 0.2
        if leftovers; then
          echo "${hook.name}: the onChange hook of ${hook.target} left this running; make it act only on what already runs:" >&2
          cat "$TMPDIR/leftovers" >&2
          exit 1
        fi
      '') hooks}
      touch $out
    '';

  themes =
    let
      render =
        name:
        let
          home =
            (hosts.t14.extendModules {
              modules = [ { var.theme = lib.mkForce name; } ];
            }).config.home-manager.users.void;
        in
        "${name} ${toString (builtins.attrValues home.lib.theme.wallpaper)} ${builtins.toJSON home.programs.ghostty.themes.stylix} ${builtins.toJSON home.programs.ghostty.settings} ${home.programs.nvf.settings.vim.builtLuaConfigRC}";
    in
    pkgs.writeText "themes" (
      lib.concatMapStringsSep "\n" render hosts.t14.config.var.themes
      + toString (builtins.attrValues (import ./themes/wallpapers.nix { inherit (pkgs) fetchurl; }))
    );
}
