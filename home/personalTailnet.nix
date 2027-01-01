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
  servers = lib.imap0 (index: name: {
    inherit name;
    port = toString (17300 + index);
  }) (import ./rexServers.nix);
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
in
{
  imports = [ ./rexHosts.nix ];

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

  rexHosts = map (server: {
    inherit (server) name;
    url = "http://127.0.0.1:${server.port}";
  }) servers;
}
