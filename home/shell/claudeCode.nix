# Claude Code on the user's own machines: plan mode, an allow list, and the sandbox. Shared pieces are in claudeCodeHost.nix.
{ config, lib, ... }:
let
  # Keys and tokens Claude never needs to read (sops age key, decrypted secrets, API keys),
  # browser profiles (cookies, saved logins) and app tokens. lw drives LibreWolf without reading its profile.
  secretDirectories = [
    "~/.ssh"
    "~/.gnupg"
    "~/.config/sops"
    "~/.config/openrouter"
    "~/.config/rclone"
    "~/.config/gh"
    "~/.local/share/keyrings"
    "/run/secrets"
    "~/.librewolf"
    "~/.config/librewolf"
    "~/.mozilla"
    "~/.config/net.imput.helium"
    "~/.config/epiphany"
    "~/.config/anthropic"
    "~/.config/vesktop"
    "~/.config/evolution"
    "~/.config/goa-1.0"
    "~/.config/kdeconnect"
  ];
in
{
  imports = [ ./claudeCodeHost.nix ];

  programs.claude-code = {
    settings = {
      skipDangerousModePermissionPrompt = false;

      permissions = {
        defaultMode = "plan";
        additionalDirectories = [ "${config.home.homeDirectory}/dev/nixus" ];
        allow = [
          "Read(./**)"
          "Write(./**)"
          "Edit(./**)"
          "Glob"
          "Grep"
          "WebSearch"
          "WebFetch"
          # fff MCP, loaded through home-manager's generated "hm" plugin.
          "mcp__plugin_hm_fff"

          # Evaluate, build, format, and inspect. Any shell command not listed
          # here prompts for approval. nix-instantiate prompts: its --eval is
          # impure by default, so it can read any file.
          "Bash(nix flake check:*)"
          "Bash(nix flake show:*)"
          "Bash(nix flake metadata:*)"
          "Bash(nix flake prefetch:*)"
          "Bash(nix eval:*)"
          "Bash(nix build:*)"
          "Bash(nix search:*)"
          "Bash(nix path-info:*)"
          "Bash(nix why-depends:*)"
          "Bash(nix derivation show:*)"
          "Bash(nix log:*)"
          "Bash(nix hash:*)"
          "Bash(nix store diff-closures:*)"
          "Bash(nix store prefetch-file:*)"
          "Bash(nix-prefetch-url:*)"
          "Bash(nixos-option:*)"
          "Bash(nixfmt:*)"
          "Bash(nixpkgs-fmt:*)"
          "Bash(statix:*)"
          "Bash(deadnix:*)"

          "Bash(cat:*)"
          "Bash(head:*)"
          "Bash(tail:*)"
          "Bash(ls:*)"
          "Bash(wc:*)"
          "Bash(grep:*)"
          "Bash(rg:*)"
          "Bash(fd:*)"
          "Bash(jq:*)"
          "Bash(fzf:*)"
          "Bash(mkdir:*)"
          "Bash(touch:*)"

          # Read-only MTP (libmtp, installed by system/mtp.nix).
          "Bash(mtp-detect:*)"
          "Bash(mtp-files:*)"
          "Bash(mtp-filetree:*)"
          "Bash(mtp-folders:*)"
          "Bash(mtp-getfile:*)"

          # Read-only git, for the history behind a file.
          "Bash(git log:*)"
          "Bash(git show:*)"
          "Bash(git diff:*)"
          "Bash(git blame:*)"
          "Bash(git status:*)"
          "Bash(git shortlog:*)"
          "Bash(git rev-parse:*)"
          "Bash(git ls-files:*)"
          "Bash(git grep:*)"

          # Branch, commit, push, and PR work. Rewrites and force pushes stay
          # denied. Plain `git checkout` prompts: it also discards file changes.
          "Bash(git add:*)"
          "Bash(git commit:*)"
          "Bash(git branch:*)"
          "Bash(git switch:*)"
          "Bash(git checkout -b:*)"
          "Bash(git fetch:*)"
          "Bash(git pull:*)"
          "Bash(git push:*)"
          "Bash(gh pr create:*)"
          "Bash(gh pr comment:*)"
          "Bash(gh pr view:*)"
          "Bash(gh pr list:*)"
          "Bash(gh pr diff:*)"
          "Bash(gh pr checks:*)"
          "Bash(gh pr status:*)"
        ];
        # Pushes that may land on master prompt.
        ask = [
          "Bash(git push)"
          "Bash(git push origin)"
          "Bash(git push *master*)"
          "Bash(git push *main*)"
          "Bash(git push *HEAD*)"
        ];
        # Refused outright, never prompted, on top of claudeCodeHost.nix's.
        deny = [
          # The host nix-daemon honors garbage collection from any user, so
          # these are only blocked here.
          "Bash(nix store gc:*)"
          "Bash(nix store delete:*)"
          "Bash(nix store optimise:*)"
          "Bash(nix-collect-garbage:*)"
          "Bash(nix-store --gc:*)"
          "Bash(nix-store --delete:*)"
          "Bash(nix-store --optimise:*)"

          # Installing or running packages from outside the project.
          "Bash(nix profile:*)"
          "Bash(nix-env:*)"
          "Bash(nix run:*)"
          "Bash(nix shell:*)"
          "Bash(nix-shell:*)"
          "Bash(nix develop:*)"

          # nix runs unsandboxed (excludedCommands), so block the flags that
          # turn an allowed eval or build into running commands
          # (builtins.exec), reading any file (--impure), or copying files
          # outside the flake into the world-readable store (-f, path:).
          # shortcut: a blacklist over nix's flag surface; on Linux nix can't
          # reach its daemon from inside the sandbox without opening every socket.
          "Bash(nix *--option*)"
          "Bash(nix *allow-unsafe*)"
          "Bash(nix *--impure*)"
          "Bash(nix *pure-eval*)"
          "Bash(nix *--file*)"
          "Bash(nix * -f *)"
          "Bash(nix *path:*)"
          "Bash(nix *../*)"
          "Bash(nix * ~*)"
          "Bash(nix *$HOME*)"
          "Bash(nix */home/*)"
          "Bash(nix */run/*)"
          "Bash(nix */etc/*)"
          "Bash(nix */root*)"
          "Bash(nix */var/*)"

          # Lock bumps are the user's job (activation is denied in claudeCodeHost.nix).
          "Bash(nix flake update:*)"
          "Bash(nix flake lock:*)"

          # Discarding uncommitted work and changing git state (history rewrites are denied in claudeCodeHost.nix).
          "Bash(git switch -f*)"
          "Bash(git switch *--force*)"
          "Bash(git switch *--discard-changes*)"
          "Bash(git clean:*)"
          "Bash(git restore:*)"
          "Bash(git merge:*)"
          "Bash(git cherry-pick:*)"
          "Bash(git revert:*)"
          "Bash(git stash:*)"
          "Bash(git config:*)"
          "Bash(git remote:*)"

          # Destructive file operations and permission changes.
          "Bash(rmdir:*)"
          "Bash(shred:*)"
          "Bash(dd:*)"
          "Bash(truncate:*)"
          "Bash(chmod:*)"
          "Bash(chown:*)"
          "Bash(chgrp:*)"

          # MTP commands that change the device.
          "Bash(mtp-delfile:*)"
          "Bash(mtp-sendfile:*)"
          "Bash(mtp-sendtr:*)"
          "Bash(mtp-format:*)"
          "Bash(mtp-newfolder:*)"
          "Bash(mtp-reset:*)"
          "Bash(mtp-emptyfolders:*)"
        ]
        # Read rules spell absolute paths with `//` (a single `/` is project-relative).
        ++ map (
          directory: "Read(${lib.optionalString (lib.hasPrefix "/" directory) "/"}${directory}/**)"
        ) secretDirectories;
      };

      sandbox = {
        enabled = true;
        autoAllowBashIfSandboxed = false;
        allowUnsandboxedCommands = false;
        # The Read deny rules above only cover the Read tool and a few known
        # commands; this blocks every sandboxed process. git push and gh pr
        # run unsandboxed, so they keep their keys.
        filesystem.denyRead = secretDirectories;
        # The sandbox blocks the nix-daemon socket and writes to ~/.cache/nix,
        # so nix can't evaluate or build inside it. Builds still run in nix's
        # own sandbox, and only the subcommands allowed above can run.
        excludedCommands = [
          "nix *"
          "nix-instantiate *"
          "nix-prefetch-url *"
          "nixos-option *"
          # The sandbox's /dev has no USB nodes, so MTP can't see devices inside it.
          "mtp-detect"
          "mtp-files"
          "mtp-filetree"
          "mtp-folders"
          "mtp-getfile"
          # The SSH remote and GitHub API aren't reachable through the sandbox proxy.
          "git fetch"
          "git fetch *"
          "git pull"
          "git pull *"
          "git push *"
          "git ls-remote *"
          "gh pr *"
        ];
      };

    };
  };
}
