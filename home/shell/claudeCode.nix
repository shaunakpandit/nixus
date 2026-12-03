{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.lib.stylix) colors;
  # The theme's own green and red: black-metal themes keep them in the Neovim plugin's diagnostics,
  # since their base0B and base08 (ANSI green and red) are other accents.
  themeColors = config.lib.theme.nvim.options.colors or { };
  added = lib.removePrefix "#" (themeColors.diag_green or colors.base0B);
  removed = lib.removePrefix "#" (themeColors.diag_red or colors.base08);
  # `amount` of `hex`, saturated 3x, over the background, as Claude Code's rgb(). A faint but
  # saturated tint shows the hue while barely moving the lightness, so dim comments stay readable.
  tint =
    amount: hex:
    let
      channels =
        source:
        map (offset: lib.fromHexString (builtins.substring offset 2 source)) [
          0
          2
          4
        ];
      color = channels hex;
      mean = lib.foldl' builtins.add 0 color / 3.0;
      saturated = map (channel: lib.max 0 (lib.min 255 (mean + 3 * (channel - mean)))) color;
      blend =
        background: channel: toString (builtins.floor (background * (1 - amount) + channel * amount + 0.5));
    in
    "rgb(${lib.concatStringsSep "," (lib.zipListsWith blend (channels colors.base00) saturated)})";
  # ANSI mode takes the terminal's (stylix's) colors. Highlights get the theme's accents instead,
  # since limited-palette themes keep ANSI blue, magenta and cyan gray, and diffs its green and red.
  # dark-ansi even for light themes: stylix's ANSI black and white are the theme's background and
  # foreground, which is what dark-ansi assumes; light-ansi paints prompts on "white", the foreground.
  theme = pkgs.writeText "claude-code-stylix-theme.json" (
    builtins.toJSON {
      name = "Stylix";
      base = "dark-ansi";
      overrides = {
        suggestion = "#${colors.base0B}";
        permission = "#${colors.base0B}";
        remember = "#${colors.base0B}";
        ide = "#${colors.base0B}";
        planMode = "#${colors.base0A}";
        autoAccept = "#${colors.base0A}";
        bashBorder = "#${colors.base0A}";
        diffAdded = tint 0.1 added;
        diffRemoved = tint 0.1 removed;
        diffAddedDimmed = tint 0.05 added;
        diffRemovedDimmed = tint 0.05 removed;
        diffAddedWord = tint 0.2 added;
        diffRemovedWord = tint 0.2 removed;
      };
    }
  );
  # Keys and tokens Claude never needs to read (sops age key, decrypted secrets, API keys).
  secretDirectories = [
    "~/.ssh"
    "~/.gnupg"
    "~/.config/sops"
    "~/.config/openrouter"
    "~/.config/rclone"
    "~/.config/gh"
    "~/.local/share/keyrings"
    "/run/secrets"
  ];
in
{
  imports = [ ./claudeCodeBase.nix ];

  # Claude Code reloads a theme file edited in place, but not a symlink home-manager re-points, so the
  # theme is copied into a plain file: `rb` and the theme toggle (home/themeToggle.nix) then apply live.
  home.activation.claudeCodeTheme = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target=${config.home.homeDirectory}/.claude/themes/stylix.json
    if [[ ! -v DRY_RUN ]] && ! ${lib.getExe' pkgs.diffutils "cmp"} -s ${theme} "$target"; then
      mkdir -p "$(dirname "$target")"
      # The symlink earlier generations linked there.
      if [[ -L $target ]]; then rm "$target"; fi
      cat ${theme} > "$target"
    fi
  '';

  programs.claude-code = {
    enable = true;
    # Auth is Claude Code's own browser login (`/login`); credentials stay in ~/.claude.
    package = pkgs.symlinkJoin {
      # Versioned name so home-manager detects >= 2.1.157 and drops the legacy --plugin-dir wrapper.
      name = "claude-code-native-${pkgs.claude-code.version}";
      paths = [ pkgs.claude-code ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      # The formatters otherwise only exist on nvim's PATH (extraPackages),
      # so expose them to Claude's shell too, with the linters from checks.nix. Node runs ponytail's hooks.
      postBuild = ''
        wrapProgram $out/bin/claude \
          --prefix PATH : ${
            lib.makeBinPath [
              pkgs.nixfmt-rs
              pkgs.nixpkgs-fmt
              pkgs.statix
              pkgs.deadnix
              pkgs.nodejs
            ]
          }
      '';
    };

    # ~/.claude/CLAUDE.md, loaded in every project alongside any project CLAUDE.md.
    context = ''
      # Global rules

      ## Code style

      - Write clean, concise code. Prefer the shortest clear solution and avoid needless abstraction, indirection, or boilerplate.
      - Don't over-comment. Comment the why (workarounds, non-obvious decisions), never the what.
      - Prefer a functional style wherever the language allows: pure functions, immutable data, expressions over statements, and `map`/`filter`/`reduce` over loops that mutate state.
      - Use full, descriptive names with no abbreviations: `number` not `num`, `index` not `idx`, `message` not `msg`, `button` not `btn`.
      - Reuse before writing. Look for an existing function that does the job, and extend or generalize it instead of adding a near-duplicate.
      - Match the style of the surrounding code.

      ## Communication

      - Be brief. Lead with the answer and skip preamble and recaps.

      ## Bash tool

      - Never run destructive commands: no `rm`, `shred`, `dd`, `truncate`, or overwriting files with redirection.
      - Never rewrite history or discard work: no `commit --amend`, `rebase`, `reset`, force-push (`--force`, `-f`, `+refspec`), `branch -D`/`-f`, or `filter-branch`.
      - Branching, committing, pulling, pushing a feature branch, and opening or commenting on PRs with `gh` are fine. Ask before pushing to master/main.
      - Never change file ownership or permissions with `chmod`, `chown`, or `chgrp`.
      - `git fetch`/`pull`/`push`/`ls-remote`, `gh pr`, and `nix` run outside the sandbox only when the command is exactly that one call. Run them alone: no `cd … &&`, pipes, `;`, `&&`, or `| tail`. The working directory is already the project.
      - Reading files, searching (see File Search block), and creating files or directories are fine.

      ## File search

      - Prefer the fff MCP tools (`find_files`, `grep`, `multi_grep`) over Glob, Grep, `find`, `rg`, or `fd` for finding files and searching code in the current project. Fall back to the built-in tools only when fff is unavailable or the target is outside the project.
    '';

    mcpServers.fff = {
      type = "stdio";
      command = lib.getExe pkgs.fff-mcp;
    };

    settings = {
      skipDangerousModePermissionPrompt = false;
      model = "opus";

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
        # Refused outright, never prompted. Activation and imperative state
        # changes are the user's job.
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

          # Activation and lock bumps are the user's job. Activation can't work
          # in the container anyway (no root, systemd, or system profile).
          "Bash(nixos-rebuild:*)"
          "Bash(home-manager:*)"
          "Bash(nix flake update:*)"
          "Bash(nix flake lock:*)"

          # History rewrites, force pushes, and discarding uncommitted work.
          # shortcut: prefix patterns miss combined short flags (`git push -uf`);
          # the CLAUDE.md rule is the backstop.
          "Bash(git push *--force*)"
          "Bash(git push -f*)"
          "Bash(git push * -f*)"
          "Bash(git push *+*)"
          "Bash(git push *--delete*)"
          "Bash(git push * -d*)"
          "Bash(git push *--mirror*)"
          "Bash(git commit *--amend*)"
          "Bash(git switch -f*)"
          "Bash(git switch *--force*)"
          "Bash(git switch *--discard-changes*)"
          "Bash(git switch -C*)"
          "Bash(git branch -M:*)"
          "Bash(git reset:*)"
          "Bash(git clean:*)"
          "Bash(git restore:*)"
          "Bash(git rebase:*)"
          "Bash(git merge:*)"
          "Bash(git cherry-pick:*)"
          "Bash(git revert:*)"
          "Bash(git stash:*)"
          "Bash(git config:*)"
          "Bash(git remote:*)"
          "Bash(git gc:*)"
          "Bash(git filter-branch:*)"
          "Bash(git update-ref:*)"
          "Bash(git branch -D:*)"
          "Bash(git branch -f:*)"
          "Bash(git tag -d:*)"
          "Bash(git reflog expire:*)"
          "Bash(git reflog delete:*)"

          # Destructive file operations and permission changes.
          "Bash(rm:*)"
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

          "Bash(sudo:*)"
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

      enableAllProjectMcpServers = false;
      theme = "custom:stylix";
    };
  };
}
