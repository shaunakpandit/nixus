{
  config,
  lib,
  pkgs,
  ...
}:
let
  # ProxyCommand for a host that sleeps: Wake-on-LAN it until sshd answers, then hand ssh the connection.
  sshWake = pkgs.writeShellApplication {
    name = "ssh-wake";
    runtimeInputs = [
      pkgs.netcat
      pkgs.wakeonlan
    ];
    text = ''
      host=$1 port=$2 mac=$3
      up() { nc -z -w 1 "$host" "$port" 2>/dev/null; }
      if ! up; then
        echo "waking $host..." >&2
        # resume from hibernate takes a while; stdout is ssh's connection, so keep wakeonlan off it
        for _ in {1..90}; do
          wakeonlan "$mac" >/dev/null
          up && break
          sleep 1
        done
      fi
      exec nc "$host" "$port"
    '';
  };
  inherit (config.lib.menu) ask pick;
  noctalia = config.programs.noctalia.enable;
in
{
  # The desktop's picker, also for home/mango: `pick` chooses a line of stdin, `ask` takes free text.
  lib.menu =
    if noctalia then
      {
        pick = "noctalia dmenu";
        ask = prompt: "noctalia dmenu --prompt=\"${prompt}\" < /dev/null";
      }
    else
      {
        pick = "fuzzel -d";
        ask = prompt: "fuzzel -d --lines=0 --prompt=\"${prompt}\"";
      };

  imports = [ ./tmux.nix ];

  home.packages = with pkgs; [
    jq
  ];

  programs.fastfetch = {
    enable = true;
    settings = {
      logo = {
        type = "small";
        source = "nixos";
      };
      modules = [
        "os"
        "kernel"
        "bios"
        "break"
        "host"
        "cpu"
        "gpu"
        "chasis"
        "break"
        "cpuusage"
        "memory"
        "physicaldisk"
        "physicalmemory"
        "break"
        "packages"
        "processes"
        "uptime"
      ];
    };
  };

  programs.zsh = {
    enable = true;
    sessionVariables = {
      MUSIC_LEAGUE_DB_URL = "mysql://mluser:mlpassword@${config.var.homelab.thoth}:33061/musicleague";
    };
    autosuggestion = {
      enable = true;
    };
    enableCompletion = true;
    initContent = ''
      source <(fzf --zsh)
      # Rex takes ctrl+t for new tabs (home/rex.nix), so fzf's file picker moves to alt+t.
      bindkey -r '^T'
      bindkey '\et' fzf-file-widget
    '';
    shellAliases = {
      rb = "${config.var.rebuildCommand}";
      # Keeps the last 2 system generations. No sudo on the second half: as root, --delete-old would delete those too.
      nc = "sudo nix-env --profile /nix/var/nix/profiles/system --delete-generations +2 && nix-collect-garbage --delete-old";
      sc = "sudo nix-store --verify --check-contents --repair";
      nixos = "cd ~/dev/nixus";
      vi = "nvim";
      vim = "nvim";
      c = "clear";
      ".." = "cd ..";
      zs = "source ~/.zshrc";
      jk = "exit";
      ms = "mango";
      faf = "fastfetch";
      ff = "ls -R | ${pick} | xargs -r nvim";
      fcl =
        if noctalia then
          "noctalia msg panel-toggle clipboard"
        else
          "cliphist list | ${pick} | cliphist decode | wl-copy";
      fgo = "${ask "google: "} | xargs -I {} xdg-open \"https://google.com/search?q={}\"";
      fh = "${ask "homemanager-options: "} | xargs -I {} xdg-open \"https://home-manager-options.extranix.com/?query={}&release=master\"";
      fo = "${ask "nix-options: "} | xargs -I {} xdg-open \"https://search.nixos.org/options?channel=unstable&query={}\"";
      gl = "git pull";
      gcam = "git commit -a -m";
      gco = "git checkout";
      gcm = "git checkout main";
      gmain = "git merge main";
      ggpush = "git push origin $(git_current_branch)";
      bios = "systemctl reboot --firmware-setup";
      hugh = "ssh hugh@${config.var.homelab.thoth}";
      rama = "ssh icarus@${config.var.homelab.rama}";
      vnc = "ssh -L 5900:localhost:5900 claudebox";
      vnct = "ssh -L 5900:localhost:5900 claudeboxtail";
      mzip = "for f in *.zip; do unzip \"$f\" -d ~/Music/NewDownloads; done";
    };
  };

  programs.fzf = {
    enable = true;
  };

  programs.bat = {
    enable = true;
  };

  programs.yazi = {
    enable = true;
    shellWrapperName = "y";
  };

  programs.btop = {
    enable = true;
    settings = {
      vim_keys = true;
    };
  };

  programs.bottom = {
    enable = true;
  };

  programs.zoxide = {
    enable = true;
  };

  programs.git = {
    enable = true;
    settings = {
      user = {
        email = lib.mkDefault "shaunakdpandit@gmail.com";
        name = "shaunakpandit";
      };
      pull = {
        rebase = false;
      };
    };
    includes = [
      {
        condition = "gitdir:~/notes/";
        contents.core.hooksPath = ".githooks";
      }
    ];
  };

  programs.ssh = {
    enable = true;
    # The legacy defaults were all OpenSSH's own defaults anyway.
    enableDefaultConfig = false;
    settings = {
      "github.com" = {
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
      };
      # Sleeps when idle (hosts/d4080); ssh wakes it first. LAN only: the packet is a local broadcast.
      "d4080 ${config.var.homelab.d4080}" = {
        HostName = config.var.homelab.d4080;
        User = "void";
        ProxyCommand = "${lib.getExe sshWake} %h %p ${config.var.homelab.d4080Mac}";
      };
      # LAN: jump through thoth to the VM's tap address (system/claudebox.nix)
      claudebox = {
        HostName = "10.100.0.2";
        User = "claude";
        ProxyJump = "hugh@${config.var.homelab.thoth}";
      };
      # Tailnet: Tailscale SSH via MagicDNS
      claudeboxtail = {
        HostName = "claudebox";
        User = "claude";
      };
    };
  };

  # Add go binaries to PATH
  home.sessionPath = [
    "$HOME/go/bin"
    "$HOME/.local/bin"
  ];

  programs.gh = {
    enable = true;
  };

  programs.lazygit = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.starship = {
    enable = true;
  };
}
