# Rex and Plexamp on this Mac reaching the personal tailnet, while the Tailscale app stays on the work one.
# A second tailscaled, in userspace networking so it adds no interface or routes, carries only what is handed to it:
# launchd listens on a loopback port per forward and pipes each connection through `tailscale nc` to its host and port.
# Rex lists each server as a host at its port. Hosts are tailnet names, so their addresses can change.
# One-time login: tailscale --socket ~/.local/share/tailscale-personal/tailscaled.sock up --hostname thea
{
  config,
  lib,
  pkgs,
  ...
}:
let
  stateDir = "${config.xdg.dataHome}/tailscale-personal";
  socket = "${stateDir}/tailscaled.sock";
  # A new claudebox VM (system/claudebox.nix) needs its name here too.
  servers =
    lib.imap0
      (index: name: {
        inherit name;
        port = toString (17300 + index);
      })
      [
        "thoth"
        "rama"
        "claudebox"
      ];
  forwards =
    map (server: {
      agent = "rex-${server.name}";
      host = server.name;
      port = "7297";
      local = server.port;
    }) servers
    ++ [
      # rama advertises this address to Plex clients (system/plexIpv6.nix); here it reaches Plex over the personal tailnet.
      {
        agent = "plex";
        host = "rama";
        port = "32400";
        local = "32400";
      }
    ];
  url = server: "http://127.0.0.1:${server.port}";
  # A stable id per name, so a rebuild doesn't make the app see new servers.
  uuid =
    name:
    let
      hash = lib.toUpper (builtins.hashString "sha256" name);
      part = start: length: builtins.substring start length hash;
    in
    "${part 0 8}-${part 8 4}-${part 12 4}-${part 16 4}-${part 20 12}";
  # The record shape the app saves for a host added with Add Remote Host; it fills in lastHostID and lastInstanceID.
  appServers = pkgs.writeText "rex-servers.json" (
    builtins.toJSON {
      formatVersion = 1;
      records = map (server: {
        id = uuid server.name;
        inherit (server) name;
        icon = "globe";
        locators = [ (url server) ];
        preferredURL = url server;
        acceptsAnonymousClients = false;
      }) servers;
    }
  );
in
{
  launchd.agents = {
    tailscale-personal = {
      enable = true;
      config = {
        ProgramArguments = [
          (lib.getExe' pkgs.tailscale "tailscaled")
          "--tun=userspace-networking"
          "--statedir=${stateDir}"
          "--socket=${socket}"
        ];
        KeepAlive = true;
        RunAtLoad = true;
      };
    };
  }
  // lib.listToAttrs (
    map (forward: {
      name = forward.agent;
      value = {
        enable = true;
        config = {
          ProgramArguments = [
            (lib.getExe' pkgs.tailscale "tailscale")
            "--socket=${socket}"
            "nc"
            forward.host
            forward.port
          ];
          inetdCompatibility.Wait = false;
          Sockets.Listeners = {
            SockNodeName = "127.0.0.1";
            SockServiceName = forward.local;
          };
        };
      };
    }) forwards
  );

  # For the rex CLI (`rex -S thoth`), which asks the server; the app keeps its own list below.
  programs.rex.config = lib.concatMapStrings (server: ''
    rex.host{ label = "${server.name}", endpoints = { "${url server}" } }
  '') servers;

  # The app's server list is JSON stored as binary data, which targets.darwin.defaults can't write.
  # This replaces the list, so hosts added in the app go away at the next rebuild. Rex reads it at launch, so a
  # newly declared server shows after Rex restarts; a running Rex may save its older list first, and the next rebuild rewrites it.
  home.activation.rexServers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run /usr/bin/defaults write com.superlogical.rex RexSync.servers -data "$(/usr/bin/xxd -p ${appServers} | /usr/bin/tr -d '\n')"
  '';
}
