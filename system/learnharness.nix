# LearnHarness (learnharness.ai): an AI tutor's web UI, teaching through `claude -p` with its own Claude login.
# At https://<host>.<tailnet>.ts.net, on the tailnet only. It has no login of its own: anyone who can open it can
# read the lessons and spend the Claude plan.
#
# One-time setup:
# 1. Before the first rebuild, which otherwise reports learnharness-serve as failed: turn on MagicDNS and
#    HTTPS Certificates at login.tailscale.com > DNS. The certificate puts the host's full name in public logs.
# 2. Sign in to Claude: sudo -u learnharness -H env -C /var/lib/learnharness "$(which claude)" auth login
# 3. In the web UI: Settings > Providers > External CLI > Claude Code, then pick the models.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = 3141;
  # Its own user, so the tutor's file tools can't read the main user's home (sops key, ssh keys).
  user = "learnharness";
  home = "/var/lib/${user}";
  tailscale = config.services.tailscale.package;
  # New connections to this host's own services, except DNS and the ephemeral ports the app's Claude bridge uses.
  loopbackRule = "OUTPUT -o lo -p tcp --syn -m owner --uid-owner ${user} -m multiport ! --dports 53,32768:65535 -j REJECT";
in
{
  users.users.${user} = {
    isSystemUser = true;
    group = user;
    inherit home;
  };
  users.groups.${user} = { };

  # Demos run in a browser here, and some local services (Pi-hole's admin) have no password.
  networking.firewall = {
    extraCommands = ''
      ip46tables -D ${loopbackRule} 2>/dev/null || true
      ip46tables -I ${loopbackRule}
    '';
    extraStopCommands = "ip46tables -D ${loopbackRule} 2>/dev/null || true";
  };

  systemd.services.learnharness = {
    description = "LearnHarness";
    after = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    path = [
      config.home-manager.users.${config.var.username}.programs.claude-code.package
      pkgs.jq
      tailscale
    ];
    environment = {
      HOME = home;
      HOSTNAME = "127.0.0.1"; # The bind address; Next listens on every interface without it.
      PORT = toString port;
      LH_DATA_DIR = "${home}/data";
      LH_AUTH_FILE = "${home}/auth.json";
      CHROME_PATH = lib.getExe pkgs.chromium; # Tests the interactive demos it writes.
    };
    # The API refuses host names it isn't told about, and the tailnet's name isn't in this repo.
    script = ''
      until LH_ALLOWED_HOSTS=$(tailscale status --json | jq -er '.Self.DNSName | rtrimstr(".") | select(. != "")'); do
        sleep 2
      done
      export LH_ALLOWED_HOSTS
      exec ${lib.getExe (pkgs.callPackage ../packages/learnharness.nix { })}
    '';
    serviceConfig = {
      User = user;
      StateDirectory = user;
      StateDirectoryMode = "0700";
      Restart = "always";
      TimeoutStopSec = 10; # An open browser tab keeps it from exiting by itself.
      # Lessons fetch web pages and run demos, so keep them off the LAN and the tailnet. LAN devices can have
      # public IPv6 addresses, so all of IPv6 is out.
      IPAddressAllow = "localhost";
      IPAddressDeny = [
        "10.0.0.0/8"
        "100.64.0.0/10"
        "169.254.0.0/16"
        "172.16.0.0/12"
        "192.168.0.0/16"
        "::/0"
      ];
      # Pi-hole shares this host: a runaway demo must not take DNS down with it.
      MemoryMax = "4G";
      CapabilityBoundingSet = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateTmp = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectSystem = "strict";
      RestrictSUIDSGID = true;
    };
  };

  # Without step 1 it fails and retries; its log has the link.
  systemd.services.learnharness-serve = {
    description = "Serve LearnHarness to the tailnet over HTTPS";
    after = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe tailscale} serve --bg --https=443 http://127.0.0.1:${toString port}";
      ExecStop = "${lib.getExe tailscale} serve --https=443 off";
      TimeoutStartSec = 30;
      Restart = "on-failure";
      RestartSec = 30;
    };
  };
}
