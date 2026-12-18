# Rex on this Mac reaching the servers on the personal tailnet, while the Tailscale app stays on the work one.
# A second tailscaled, in userspace networking so it adds no interface or routes, carries only what is handed to it:
# launchd listens on a loopback port per server and pipes each connection through `tailscale nc` to its Rex (7297),
# and Rex lists each server as a host at its port. Servers are tailnet names, so their addresses can change.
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
    map (server: {
      name = "rex-${server.name}";
      value = {
        enable = true;
        config = {
          ProgramArguments = [
            (lib.getExe' pkgs.tailscale "tailscale")
            "--socket=${socket}"
            "nc"
            server.name
            "7297"
          ];
          inetdCompatibility.Wait = false;
          Sockets.Listeners = {
            SockNodeName = "127.0.0.1";
            SockServiceName = server.port;
          };
        };
      };
    }) servers
  );

  programs.rex.config = lib.concatMapStrings (server: ''
    rex.host{ label = "${server.name}", endpoints = { "http://127.0.0.1:${server.port}" } }
  '') servers;
}
