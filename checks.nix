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
