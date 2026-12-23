# LearnHarness (learnharness.ai): an AI tutor's web UI, teaching through `claude -p` with its own Claude login.
# At https://<host>.<tailnet>.ts.net, on the tailnet only. It has no login of its own: anyone who can open it can
# read the lessons and spend the Claude plan.
#
# In /var/lib/learnharness:
#   data  lessons, knowledge graph, notes and settings; backed up to github.com/shaunakpandit/education
#   home  the Claude login and any API keys; not backed up
# Setup steps are above the container below.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = toString 3141;
  # Only this container's user, inside and out: a process that escapes owns nothing here but these folders.
  user = "learnharness";
  uid = 3141;
  state = "/var/lib/learnharness";
  home = "/home/${user}";
  bridge = "br-learnharness";
  tailscale = config.services.tailscale.package;

  # Only /etc: the programs come from the host's Nix store, mounted read-only. With Chromium inside, the image is over
  # 2 GB and Docker would import it again on every start.
  image = pkgs.dockerTools.streamLayeredImage {
    name = "learnharness";
    tag = "latest"; # An upgrade takes the tag, so the weekly prune can remove the old image.
    contents = [
      pkgs.dockerTools.caCertificates
      (pkgs.dockerTools.fakeNss.override {
        extraPasswdLines = [ "${user}:x:${toString uid}:${toString uid}::${home}:/bin/false" ];
        extraGroupLines = [ "${user}:x:${toString uid}:" ];
      })
    ];
  };

  # Lessons fetch web pages and run demos in a browser, so new connections go to the internet only: not to the LAN,
  # the tailnet, or this host, whose Pi-hole admin has no password. Matched before Docker rewrites addresses.
  internetOnly = "PREROUTING -t mangle -i ${bridge} -m conntrack --ctstate NEW -d 10.0.0.0/8,100.64.0.0/10,169.254.0.0/16,172.16.0.0/12,192.168.0.0/16 -j DROP";

  # The first start's settings; later changes in the web UI stay.
  settings = (pkgs.formats.json { }).generate "learnharness-settings.json" {
    version = 1;
    claudeCode.enabled = true;
    models =
      lib.mapAttrs
        (_: id: {
          model = {
            provider = "claude-code";
            inherit id;
          };
        })
        {
          strong = "opus"; # teaching
          cheap = "sonnet"; # research, demos and the knowledge graph
          vision = "sonnet";
        };
  };

  # Works on a fresh clone the container can't see: it could plant a git hook in a repo it can write, and an interrupted
  # run or a refused push can't block the next one.
  backup = pkgs.writeShellApplication {
    name = "learnharness-backup";
    runtimeInputs = with pkgs; [
      curl
      git
      jq
      openssh
      rsync
    ];
    text = ''
      export GIT_SSH_COMMAND="ssh -i ${config.sops.secrets.learnharness_deploy_key.path} -o IdentitiesOnly=yes -o ConnectTimeout=10"
      export GIT_{AUTHOR,COMMITTER}_NAME=LearnHarness GIT_{AUTHOR,COMMITTER}_EMAIL=learnharness@${config.var.hostname}
      cd "$(mktemp -d)"
      git clone -q --depth 1 git@github.com:shaunakpandit/education.git .

      # Named folders only: the rest is downloaded speech models and debug logs. Skips links, and files over GitHub's
      # 100 MB limit.
      rsync -rc --max-size=95M --delete --delete-excluded --exclude='*credentials*' --exclude=.git \
        --include=/{chats,graph,jobs,core-plugin-data,plugins,prompts,themes}/ --include='/*/**' \
        --include=/settings.json --exclude='*' ${state}/data/ data/

      # The app's own Markdown export. Skipped while it's down.
      mkdir -p lessons
      fetch() { curl -fsS --max-time 60 --max-filesize 50M --remove-on-error "$@"; }
      if chats=$(fetch http://127.0.0.1:${port}/api/chats); then
        rm -f lessons/*.md
        jq -r '.chats[] | select(.id | test("^[a-z0-9_]+$")) |
          "\(.id) \(.title | ascii_downcase | gsub("[^a-z0-9]+"; "-") | .[:60] | rtrimstr("-"))"' <<< "$chats" |
          while read -r id title; do
            fetch "http://127.0.0.1:${port}/api/chats/$id/markdown" -o "lessons/$title-''${id##*_}.md" || true
          done
      fi

      git add -Af data lessons # -f: a .gitignore among the lessons must not hide any.
      git diff --cached --quiet || git commit -q -m "Lessons, $(date '+%F %R')"
      git push -q
    '';
  };
  backupSandbox = {
    Type = "oneshot";
    User = user;
    MemoryMax = "1G";
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectHome = true;
    ProtectSystem = "strict";
  };
in
{
  imports = [ ../system/sops.nix ];

  users.users.${user} = {
    inherit uid;
    isSystemUser = true;
    group = user;
  };
  users.groups.${user}.gid = uid;

  systemd.tmpfiles.rules = [
    "d ${state}/data 0700 ${user} ${user} -"
    "d ${state}/home 0700 ${user} ${user} -"
    "C ${state}/data/settings.json 0600 ${user} ${user} - ${settings}"
  ];

  # One-time setup, the parts that live in accounts rather than on this host:
  # 1. Tailscale, before the first rebuild, which otherwise reports learnharness-serve as failed: turn on MagicDNS and
  #    HTTPS Certificates at login.tailscale.com > DNS. The certificate puts the host's full name in public logs.
  # 2. GitHub: add this deploy key, with write access, at github.com/shaunakpandit/education/settings/keys
  #      ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOYF1o2X4i87h57oxolT7o6g2wW4AtvcLfeG+RzzxAiw learnharness@rama
  # 3. Claude, after the rebuild: docker exec -it learnharness claude auth login
  virtualisation.oci-containers.containers.learnharness = {
    image = "${image.imageName}:${image.imageTag}";
    imageStream = image;
    pull = "never";
    cmd = [ (lib.getExe (pkgs.callPackage ../packages/learnharness.nix { })) ];
    user = "${toString uid}:${toString uid}";
    ports = [ "127.0.0.1:${port}:${port}" ];
    networks = [ "learnharness" ];
    volumes = [
      "/nix/store:/nix/store:ro"
      "${state}/data:/data"
      "${state}/home:${home}"
    ];
    tmpFs."/tmp" = [ "mode=1777" ];
    environment = {
      HOME = home;
      HOSTNAME = "0.0.0.0";
      PORT = port;
      LH_DATA_DIR = "/data";
      LH_AUTH_FILE = "${home}/auth.json";
      PATH = lib.makeBinPath [
        config.home-manager.users.${config.var.username}.programs.claude-code.package
      ];
      CHROME_PATH = lib.getExe pkgs.chromium; # Tests the interactive demos it writes.
    };
    environmentFiles = [ "/run/learnharness/env" ];
    capabilities.ALL = false;
    extraOptions = [
      "--read-only"
      "--security-opt=no-new-privileges"
      "--init" # Reaps the browser's leftover processes.
      # Pi-hole shares this host: a runaway demo must not take DNS down with it.
      "--memory=4g"
      "--pids-limit=1024"
    ];
  };

  systemd.services.docker-learnharness = {
    after = [ "tailscaled.service" ];
    path = [
      pkgs.jq
      tailscale
    ];
    # The API refuses host names it isn't told about; asking Tailscale keeps this right if the tailnet is renamed.
    preStart = ''
      name=$(tailscale status --json | jq -er '.Self.DNSName | rtrimstr(".") | select(. != "")')
      echo "LH_ALLOWED_HOSTS=$name" > /run/learnharness/env
      docker network inspect learnharness > /dev/null 2>&1 ||
        docker network create --opt com.docker.network.bridge.name=${bridge} learnharness
    '';
    serviceConfig = {
      RuntimeDirectory = "learnharness";
      Restart = lib.mkForce "always";
      RestartSec = 10;
    };
  };

  # Delete first so firewall reloads do not stack duplicate rules.
  networking.firewall = {
    extraCommands = ''
      iptables -D ${internetOnly} 2>/dev/null || true
      iptables -I ${internetOnly}
    '';
    extraStopCommands = "iptables -D ${internetOnly} 2>/dev/null || true";
  };

  # Without setup step 1 it fails and retries; its log has the link.
  systemd.services.learnharness-serve = {
    description = "Serve LearnHarness to the tailnet over HTTPS";
    after = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${lib.getExe tailscale} serve --bg --https=443 http://127.0.0.1:${port}";
      ExecStop = "${lib.getExe tailscale} serve --https=443 off";
      TimeoutStartSec = 30;
      Restart = "on-failure";
      RestartSec = 30;
    };
  };

  sops.secrets.learnharness_deploy_key = {
    sopsFile = ../secrets/learnharness.yaml;
    owner = user;
  };
  programs.ssh.knownHosts."github.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

  # Three triggers, each committing only what changed: every hour, five minutes after a lesson is saved, and before the
  # container stops.
  systemd.services.learnharness-backup = {
    description = "Back up LearnHarness to GitHub";
    startAt = "hourly";
    serviceConfig = backupSandbox // {
      ExecStart = lib.getExe backup;
      TimeoutStartSec = "15min";
    };
  };

  # The first save starts the timer; saves while it runs wait for the same backup.
  systemd.paths.learnharness-backup = {
    wantedBy = [ "multi-user.target" ];
    pathConfig = {
      PathChanged = map (directory: "${state}/data${directory}") [
        ""
        "/chats"
        "/graph"
        "/jobs"
      ];
      Unit = "learnharness-backup-soon.timer";
    };
  };
  systemd.timers.learnharness-backup-soon.timerConfig = {
    OnActiveSec = "5min";
    RemainAfterElapse = false; # Lets the next save start it again.
    Unit = "learnharness-backup.service";
  };

  # Ordered after the container, so it stops first, while the app can still export its lessons.
  systemd.services.learnharness-backup-on-stop = {
    description = "Back up LearnHarness before it stops";
    after = [ "docker-learnharness.service" ];
    partOf = [ "docker-learnharness.service" ];
    wantedBy = [ "docker-learnharness.service" ];
    serviceConfig = backupSandbox // {
      RemainAfterExit = true;
      ExecStop = lib.getExe backup;
      TimeoutStopSec = "1min";
    };
  };
}
