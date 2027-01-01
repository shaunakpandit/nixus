# Isolated microVMs where Claude runs with full permissions: internet plus home DNS only, no LAN/tailnet/host services
# (nor each other). The host lists them in claudebox.boxes.<name>; adding one is a line there plus steps 2-4 below for it.
# Below, <name> is the VM's name and <index> its claudebox.boxes.<name>.index.
#
# Compute is pooled: every box sees claudebox.cpus vCPUs and claudebox.mem RAM, and claudebox.slice caps all of them together.
# The balloon's free-page reporting hands memory a guest frees back to thoth, so idle boxes hold little.
# shortcut: guest page cache is only returned under pressure (thoth swaps it); add DAMON reclaim in the guest if the slice keeps hitting MemoryHigh.
#
# gpu = true shares thoth's GPU through virgl: the guest's OpenGL is replayed on the host card.
# This exposes virglrenderer and the host NVIDIA driver to a guest with root, a larger escape surface, so it's opt-in per box.
#
# One-time setup:
# 1. Tailnet policy (login.tailscale.com > Access controls). Edit, don't replace the file:
#      add     "tagOwners": { "tag:claudebox": ["autogroup:admin"] },
#      change  the allow-all grant's "src": ["*"] to "src": ["autogroup:member"]
#      append  to "ssh": { "action": "accept", "src": ["autogroup:member"], "dst": ["tag:claudebox"], "users": ["claude"] }
#    Tagged nodes aren't members, so claudebox can't reach out. Other tagged nodes need their own grants.
#    Make sure no "autoApprovers" entry matches tag:claudebox, and never approve routes or exit nodes it advertises.
#    add tests, so the console rejects any later policy edit that lets claudebox out
#    (thoth, rama, dietpi, iphone171, and thoth's 192.168.4.28/32 subnet route; add new devices here as they join):
#      "tests": [
#        { "src": "tag:claudebox", "deny": [
#            "100.67.36.10:22", "100.67.36.10:3000", "192.168.4.28:22",
#            "100.94.125.114:22", "100.102.220.56:22", "100.102.220.56:53", "100.116.199.110:443" ] },
#        { "src": "cfdyg4mhtp@privaterelay.appleid.com", "accept": [ "tag:claudebox:22" ] }
#      ],
#      "sshTests": [
#        { "src": "cfdyg4mhtp@privaterelay.appleid.com", "dst": [ "tag:claudebox" ], "accept": [ "claude" ], "deny": [ "root" ] }
#      ]
# 2. Auth key: Settings > Keys > Generate auth key, with tag:claudebox and not reusable.
#    From thoth: ssh claude@10.100.<index>.2, put the key in /var/lib/tailscale-authkey, then on thoth:
#      sudo systemctl restart microvm@<name>
# 3. GitHub token: github.com/settings/personal-access-tokens/new (fine-grained)
#    Repository access: All repositories. Permissions: Contents read/write, Pull requests read/write, Issues read/write. Nothing else.
#    In the VM:
#       1. gh auth login --with-token
#       2. paste token and hit enter
#       3. ctrl+d
# 4. In the VM: claude /login
# 5. Browser: ssh -L 5900:localhost:5900 claudebox, open a VNC viewer on localhost:5900,
#    and sign in to claude.ai in the Claude extension (same account as step 4). Also sign in to any sites Claude should use.
#
# Use: ssh claudebox (or ssh claude@<name> over tailscale), tmux, claude (aliased to --dangerously-skip-permissions),
#   or the Rex app's Add Remote Host with http://<name>:7297.
#
# Persistence: the guest root is rebuilt from this file on every boot. Images in /var/lib/microvms/<name>/ on thoth keep:
#   home.img     /home: repos, ~/.claude (login, sessions), ~/.config/gh (token)
#   nix-rw.img   /nix/.rw-store: store paths built or fetched inside the VM
#   var-lib.img  /var/lib: tailscale identity and auth key, SSH host key
#   var-log.img  /var/log: the journal of earlier boots
# ~/shared lives on thoth (~/<name>, backed by /var/lib/claudebox/<name>) and survives a reset.
#
# Reset (on thoth): sudo systemctl stop microvm@<name>, delete the images to wipe, sudo systemctl start microvm@<name>.
#   Empty images are recreated at boot. Deleting only nix-rw.img keeps all logins; only home.img needs steps 3-4 again.
#   After deleting var-lib.img: remove the old <name> node in the tailscale console (or it rejoins as <name>-1),
#   redo steps 2-4, and drop the stale <name> / 10.100.<index>.2 entries from known_hosts.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.claudebox;
  inherit (cfg) boxes;
  # Ahead of the channel, as in home/shell/claudeCodeHost.nix.
  claude-code =
    pkgs.callPackage "${inputs.nixpkgs-master}/pkgs/by-name/cl/claude-code/package.nix"
      { };
  tap = name: "vm-${name}";
  # Host side of the VM's ~/shared, owned by the host user (uid 1000 on both sides).
  shared = name: "/home/${config.var.username}/${name}";
  backing = name: "/var/lib/claudebox/${name}";
  dns = config.var.homelab.pihole;
  # Guest traffic other than replies, dropped in mangle (after conntrack, before Docker's DNAT) so replies to host-initiated SSH still pass.
  # Matching everything but ESTABLISHED,RELATED also catches INVALID packets, which a NEW-only match would let through.
  blocked = [
    "10.0.0.0/8"
    "172.16.0.0/12"
    "192.168.0.0/16"
    "100.64.0.0/10"
    "169.254.0.0/16"
  ];
  # -I prepends, so the DNS accepts (inserted last) end up above the drops.
  specs =
    map (range: "-d ${range} -j DROP") blocked
    ++ map (protocol: "-d ${dns} -p ${protocol} --dport 53 -j ACCEPT") [
      "udp"
      "tcp"
    ];
  # Only deletes may fail (rule absent); a failed insert must fail the firewall unit instead of silently leaving the guest unisolated.
  rules =
    flag: interface:
    lib.concatMapStringsSep "\n"
      (command: command + lib.optionalString (flag == "-D") " 2>/dev/null || true")
      (
        map (
          spec:
          "iptables -t mangle ${flag} PREROUTING -i ${interface} -m conntrack ! --ctstate ESTABLISHED,RELATED ${spec}"
        ) specs
        # The guest has root and can re-enable IPv6; tailscale turns on host IPv6 forwarding, and link-local would reach host ports.
        ++ [ "ip6tables -t raw ${flag} PREROUTING -i ${interface} -j DROP" ]
      );

  # Backs up the CLAUDE.md git rules below; Claude has root in the guest, so it's a guard against accidents only.
  prePush = pkgs.writeShellScript "pre-push" ''
    zero=0000000000000000000000000000000000000000
    while read -r localRef localSha remoteRef remoteSha; do
      case "$remoteRef" in
        refs/heads/main | refs/heads/master)
          echo "claudebox: no direct pushes to $remoteRef, open a PR" >&2
          exit 1
          ;;
      esac
      if [ "$localSha" = "$zero" ]; then
        echo "claudebox: deleting remote branches is not allowed" >&2
        exit 1
      fi
      if [ "$remoteSha" != "$zero" ] && ! git merge-base --is-ancestor "$remoteSha" "$localSha"; then
        echo "claudebox: non-fast-forward push to $remoteRef rejected" >&2
        exit 1
      fi
    done
  '';

  # Headless virtio-gpu-gl: qemu on thoth renders the guest's OpenGL with virglrenderer; VirtualGL shows it on Xvfb :1.
  gpuGuest = {
    microvm.graphics = {
      enable = true;
      backend = "headless";
    };
    hardware.graphics.enable = true;
    # Over ssh DISPLAY is unset and vglrun guesses the ssh client's address instead; :1 is the VM's only display.
    environment.sessionVariables.DISPLAY = ":1";
    environment.systemPackages = [
      pkgs.virtualgl
      pkgs.mesa-demos
    ];
    environment.etc."claude-code/CLAUDE.md".text = lib.mkAfter ''

      ## GPU

      The VM has a virgl GPU backed by the host's GTX 1080 Ti, which other VMs share. Run OpenGL apps
      (e.g. a Minecraft client) on display :1 through VirtualGL so they render on it and show up over VNC:
      `vglrun -d egl <command>` (DISPLAY is already :1). Check with `vglrun -d egl glxinfo -B`.
      LWJGL dlopens libGL and X11, so the client's dev shell must put them (libGL, libX11, libXcursor, libXrandr,
      libXi, libXxf86vm, plus /run/opengl-driver/lib) on LD_LIBRARY_PATH.
    '';
  };

  guest = name: box: {
    microvm = {
      hypervisor = "qemu";
      vcpu = cfg.cpus;
      inherit (cfg) mem;
      balloon = true;
      interfaces = [
        {
          type = "tap";
          id = tap name;
          mac = "02:00:00:c1:a0:${lib.fixedWidthString 2 "0" (lib.toHexString box.index)}";
        }
      ];
      volumes = [
        {
          image = "home.img";
          mountPoint = "/home";
          # microvm.nix uses size only when it creates the image; growing an existing one is manual (truncate + resize2fs).
          size = 81920;
        }
        {
          image = "nix-rw.img";
          mountPoint = "/nix/.rw-store";
          size = 20480;
        }
        # The guest root is ephemeral; this keeps tailscale's identity and the SSH host key across reboots.
        {
          image = "var-lib.img";
          mountPoint = "/var/lib";
          size = 10240;
        }
        # Keeps the journal, so a problem can still be diagnosed after the restart that cleared it.
        {
          image = "var-log.img";
          mountPoint = "/var/log";
          size = 2048;
        }
      ];
      writableStoreOverlay = "/nix/.rw-store";
      shares = [
        {
          proto = "virtiofs";
          tag = "shared";
          source = shared name;
          mountPoint = "/home/claude/shared";
        }
      ];
    };

    networking.hostName = name;
    # IPv6 stays on so tailscale0 gets its tailnet IPv6 address, which Rex's tailnet listener binds (it fails to start without it).
    # The guest still has no IPv6 path out: thoth drops all IPv6 from the tap (see rules above).
    systemd.network = {
      enable = true;
      networks."20-lan" = {
        matchConfig.Type = "ether";
        address = [ "10.100.${toString box.index}.2/24" ];
        gateway = [ "10.100.${toString box.index}.1" ];
        dns = [ dns ];
      };
    };

    services.openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
      hostKeys = [
        {
          path = "/var/lib/ssh/ssh_host_ed25519_key";
          type = "ed25519";
        }
      ];
    };
    # Inbound only: the tailnet policy gives tag:claudebox no outbound grants, so other nodes drop its traffic.
    # Tailscale SSH authenticates by tailnet identity, so other devices need no keys in here.
    services.tailscale = {
      enable = true;
      authKeyFile = "/var/lib/tailscale-authkey";
      extraUpFlags = [
        "--ssh"
        "--advertise-tags=tag:claudebox"
        "--accept-dns=false"
      ];
    };
    # Rex server (as in system/rex.nix); inbound only, so the VM still can't reach the tailnet.
    users.users.claude.linger = true;
    networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 7297 ];

    environment.shellAliases.claude = "claude --dangerously-skip-permissions --chrome";
    # Ponytail plugin, status line and effort shared with the hosts.
    # Stylix themes nvim (and auto-imports its home-manager module for the user below).
    imports = [
      inputs.home-manager.nixosModules.home-manager
      inputs.stylix.nixosModules.stylix
      ./stylix.nix
    ]
    ++ lib.optional box.gpu gpuGuest;
    home-manager = {
      useGlobalPkgs = true;
      # /home persists, so files Claude or tools created there must not block activation.
      backupFileExtension = "hm-backup";
      # home/nvim imports nvf's module from inputs.
      extraSpecialArgs = { inherit inputs; };
      users.claude = {
        imports = [
          ../home/shell/claudeCodeBase.nix
          ../home/shell/claudeRex.nix
          ../home/shell/tmux.nix
          ../home/shell/tuicr.nix
          ../home/nvim
          ../home/rex.nix
        ];
        services.rex = {
          enable = true;
          extraListen = [ "tailnet://:7297" ];
          # A tagged node has no owner, so Rex's default owner-only rule would admit nobody; the tailnet policy limits callers to members.
          extraArgs = [ "--tailnet-allow-identified" ];
        };
        # Rex exits if tailscale has no address yet, and a user unit can't be ordered after tailscaled.
        # Capped, and "-" ignores a timeout: activation waits for this, and logins wait for activation.
        systemd.user.services.rex.Service.ExecStartPre = "-${lib.getExe pkgs.tailscale} wait --timeout=5s";
        # Home Manager finds the links to clean up through the previous generation, which a rebuilt VM's store no longer has.
        home.activation.removeStaleLinks = inputs.home-manager.lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          run find "$HOME" -xdev -xtype l -lname '/nix/store/*-home-manager-files/*' -delete \
            || warnEcho "Some stale Home Manager links could not be removed"
        '';
        # Lets home.shellAliases (tm, tmm, tmn) reach the login shell.
        programs.bash.enable = true;
        # Claude owns ~/.claude here and writes settings.json itself, which blocks a read-only symlink; merge into it instead.
        programs.claude-code.mutableSettings = true;
        programs.claude-code.package = claude-code;
        # Teaches Claude the agent-browser CLI (ships with the package).
        programs.claude-code.skills.agent-browser = "${pkgs.agent-browser}/skills/agent-browser";
        home.stateVersion = "26.05";
      };
    };
    # Headed Chrome with a persistent profile on a virtual display, driven via the Claude in Chrome extension.
    # Sites flag headless browsers; the owner watches and handles logins/CAPTCHAs over VNC (localhost only, reached by ssh -L).
    programs.chromium = {
      enable = true;
      extensions = [ "fcoeoabgfenejglbffodgkkbkcdhcgfn" ];
    };
    systemd.services =
      let
        service = command: {
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            User = "claude";
            ExecStart = command;
            Restart = "always";
          };
        };
      in
      {
        claudebox-xvfb = service "${pkgs.xvfb}/bin/Xvfb :1 -screen 0 1920x1080x24 -nolisten tcp";
        claudebox-vnc =
          service "${lib.getExe pkgs.x11vnc} -display :1 -localhost -forever -shared -nopw"
          // {
            requires = [ "claudebox-xvfb.service" ];
            after = [ "claudebox-xvfb.service" ];
          };
        claudebox-chrome =
          service "${lib.getExe pkgs.google-chrome} --no-first-run --password-store=basic"
          // {
            requires = [ "claudebox-xvfb.service" ];
            after = [ "claudebox-xvfb.service" ];
            environment.DISPLAY = ":1";
            unitConfig.RequiresMountsFor = [ "/home/claude" ];
          };
      };
    # Use nixpkgs' chromium instead of agent-browser downloading its own.
    environment.variables.AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe pkgs.chromium;
    # The flake source this VM was built from, referenced by the CLAUDE.md below.
    environment.etc.nixus.source = inputs.self;
    environment.etc."claude-code/CLAUDE.md".text = ''
      # claudebox

      You are running in an isolated VM built for long, autonomous dev work. You have full root here.
      The VM can reach the internet but not the owner's LAN or tailnet, so don't try.

      ## Shared directory

      `~/shared` (`/home/claude/shared`) is shared live with the owner's host machine. Use it to hand over
      notes, reports and other markdown, and to read files the owner drops in for you. The owner reads everything
      written here, so never put secrets or tokens in it. Keep repos and build output out of it, in `~` instead.

      ## Owner's NixOS config

      `/etc/nixus` is a read-only snapshot of github.com/shaunakpandit/nixus, the flake that builds the owner's
      machines (t14, d4080, thea, m4pro, thoth, rama) and this VM. It's as of thoth's last rebuild and may trail GitHub.
      Look there only when a task concerns the owner's machines, tools or setup: read its CLAUDE.md first, then just the files you need.
      To change it: `gh repo clone shaunakpandit/nixus ~/nixus` (or `git pull` an existing clone), branch, and open a PR
      following that CLAUDE.md. You can't rebuild or activate the owner's hosts from here.

      ## Browser

      A real, headed Google Chrome runs on display :1 with a persistent profile and the Claude in Chrome extension.
      Use the Chrome tools (claude runs with `--chrome`) for real websites; agent-browser is headless and fine for quick, simple pages.

      The owner can watch the browser over VNC. If a site shows a CAPTCHA, a login wall, try to get past once then stop and
      ask the owner to handle it. For other issues you cannot get past after an attempt, also ask the owner to handle it

      The headed Chrome browser has a tutamail email logged in for your use. when using the browser, do not sign into it 
      using the shown google account. Never sign into the browser, or accept signing into the browser

      ## Git and GitHub rules

      These are hard rules. A pre-push hook backs them up, but don't rely on it and never bypass it (no `--no-verify`, no editing `core.hooksPath`).

      - Never push to `main` or `master`. Do all work on a new branch named for the task.
      - Always raise a pull request with `gh pr create` for new work. Never merge your own PRs; the owner reviews and merges.
      - Never force push (`--force`, `--force-with-lease`, `+refspec`).
      - Never rewrite published history: no `rebase`, `commit --amend`, `reset`, or `filter-branch` on commits that were pushed.
      - Never delete remote branches, tags, or repositories.
      - If a task seems to need any of the above, stop and say so in the PR or your final message instead.
    '';
    users.users.claude = {
      isNormalUser = true;
      # Matches the host user so files in ~/shared are owned correctly on both sides.
      uid = 1000;
      extraGroups = [ "wheel" ];
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICmL0OiFEZ/l2usxzvKkje514gDkfUg6JpArW7CoguxX shaunakdpandit@gmail.com"
        # void@t14
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOST1BDY81RViIwoRqex1mYipRpRdDf3fwBgUAYmusVS shaunakdpandit@gmail.com"
        # d4080
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN0OZl5eLygv+nEhrKMyVCgnsl5Pu01xAu1fUh6zXq3C shaunakdpandit@gmail.com"
      ];
    };
    security.sudo.wheelNeedsPassword = false;
    # Without swap the kernel OOM killer fires late and the VM thrashes for minutes; this kills the biggest process first.
    services.earlyoom.enable = true;

    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    # nix-rw.img survives a restart but Nix's database doesn't, so whatever was built before it is garbage nothing else removes.
    nix.gc = {
      automatic = true;
      dates = "weekly";
    };
    programs.git = {
      enable = true;
      config = {
        credential."https://github.com".helper = "!gh auth git-credential";
        user.name = "Claude (${name})";
        user.email = "shaunakdpandit@gmail.com";
        core.hooksPath = "/etc/git-hooks";
      };
    };
    environment.etc."git-hooks/pre-push".source = prePush;

    environment.systemPackages = with pkgs; [
      claude-code
      dig
      git
      gh
      ripgrep
      fzf
      fd
      jq
      curl
      tmux
      # Lets ssh sessions from ghostty (TERM=xterm-ghostty) work with clear, nvim and tmux.
      ghostty.terminfo
      nodejs
      python3
      gcc

      # Headless browser
      agent-browser
      chromium

      # Go
      go
      gopls
      golangci-lint
      delve

      # JavaScript / TypeScript
      typescript
      typescript-language-server
      pnpm
      bun

      # OSINT
      whois
      theharvester
      amass
      subfinder
      dnsx
      dnsrecon
      sherlock
      maigret
      holehe
      exiftool
      waybackurls
      gau

      # Active scanning: targets and the ISP see the home IP, so these stay off until
      # the VM's traffic is routed through a VPN on thoth (e.g. Proton WireGuard, policy-routed for 10.100.0.0/24).
      # nmap
      # naabu
      # httpx
      # katana
      # nuclei
      # ffuf
      # gobuster
      # nikto
      # whatweb
      # wafw00f
      # testssl
      # sqlmap
      # hydra

      # Security (offline / local)
      john
      trufflehog
      gitleaks
      # shortcut: upstream test_emudhra fails against nixpkgs' current CA bundle; drop the override once nixpkgs fixes it.
      (mitmproxy.overridePythonAttrs { doCheck = false; })
      tcpdump
      socat
      binwalk
      radare2
      yara
      seclists
    ];

    system.stateVersion = "26.05";
  };
in
{
  imports = [ inputs.microvm.nixosModules.host ];

  options.claudebox = {
    # Pool shared by all boxes: each sees all of it, claudebox.slice caps their sum.
    cpus = mkOption {
      type = types.ints.positive;
      default = 16;
    };
    # MiB. Headed Chrome on Xvfb alone wants a few GiB.
    mem = mkOption {
      type = types.ints.positive;
      default = 32768;
    };
    boxes = mkOption {
      description = "claudebox VMs by name (also the guest hostname and tailscale node name).";
      default = { };
      type = types.attrsOf (
        types.submodule {
          options = {
            # Picks the VM's subnet 10.100.<index>.0/24 and MAC; never reuse one, or known_hosts and leases go stale.
            index = mkOption { type = types.ints.u8; };
            gpu = lib.mkEnableOption "the host GPU, shared through virgl";
          };
        }
      );
    };
  };

  config = {
    assertions = [
      {
        assertion = lib.allUnique (lib.mapAttrsToList (_: box: box.index) boxes);
        message = "claudebox.boxes: two VMs share an index; give each its own claudebox.boxes.<name>.index.";
      }
    ]
    ++ lib.mapAttrsToList (name: _: {
      assertion = lib.stringLength (tap name) <= 15;
      message = "claudebox.boxes.${name}: rename it to at most 12 characters; its tap ${tap name} exceeds the 15-character interface limit.";
    }) boxes;

    microvm.vms = lib.mapAttrs (name: box: { config = guest name box; }) boxes;

    systemd.network = {
      enable = true;
      networks = lib.mapAttrs' (
        name: box:
        lib.nameValuePair "20-${tap name}" {
          matchConfig.Name = tap name;
          address = [ "10.100.${toString box.index}.1/24" ];
        }
      ) boxes;
    };
    networking.networkmanager.unmanaged = map tap (lib.attrNames boxes);

    # The guest has root and virtiofsd runs as root, so it could plant setuid or device files; this mount
    # neuters them on the host. The backing directory is root-only so the share is reachable only through it.
    systemd.tmpfiles.rules = [
      "d /var/lib/claudebox 0700 root root -"
    ]
    ++ lib.concatMap (name: [
      "d ${backing name} 0755 ${config.var.username} users -"
      "d ${shared name} 0755 ${config.var.username} users -"
    ]) (lib.attrNames boxes);
    fileSystems = lib.mapAttrs' (
      name: _:
      lib.nameValuePair (shared name) {
        device = backing name;
        fsType = "none";
        options = [
          "bind"
          "nosuid"
          "nodev"
          "noexec"
        ];
      }
    ) boxes;
    # MemoryHigh, not MemoryMax: over the pool, thoth reclaims and swaps instead of OOM-killing a whole VM.
    systemd.slices.claudebox.sliceConfig = {
      CPUQuota = "${toString (cfg.cpus * 100)}%";
      MemoryHigh = "${toString cfg.mem}M";
    };
    systemd.services =
      lib.mapAttrs' (
        name: _:
        lib.nameValuePair "microvm-virtiofsd@${name}" { unitConfig.RequiresMountsFor = [ (shared name) ]; }
      ) boxes
      # On the template: every microVM on the host is a claudebox.
      // {
        "microvm@".serviceConfig.Slice = "claudebox.slice";
      };
    # qemu (user microvm) opens the host GPU's render node for virgl.
    users.users.microvm.extraGroups = lib.mkIf (lib.any (box: box.gpu) (lib.attrValues boxes)) [
      "render"
      "video"
    ];
    networking.nat = {
      enable = true;
      internalInterfaces = map tap (lib.attrNames boxes);
      externalInterface = "enp5s0";
    };
    # Delete first so firewall reloads do not stack duplicate rules.
    networking.firewall.extraCommands = lib.concatMapStringsSep "\n" (
      name: rules "-D" (tap name) + "\n" + rules "-I" (tap name)
    ) (lib.attrNames boxes);
    networking.firewall.extraStopCommands = lib.concatMapStringsSep "\n" (name: rules "-D" (tap name)) (
      lib.attrNames boxes
    );
  };
}
