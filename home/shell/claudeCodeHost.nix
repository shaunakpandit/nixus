# The Claude Code every host runs, whatever its permissions: theme, wrapped package, global CLAUDE.md, fff MCP,
# and the denies no permission policy lifts. A policy (claudeCode.nix, claudeUnbound.nix) imports this and adds its own rules.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  # Master's recipe built with this nixpkgs, so only the Claude Code release is newer.
  claude-code =
    pkgs.callPackage "${inputs.nixpkgs-master}/pkgs/by-name/cl/claude-code/package.nix"
      { };
  inherit (config.lib.stylix) colors;
  # The theme's own green and red: black-metal themes keep them in the Neovim plugin's diagnostics,
  # since their base0B and base08 (ANSI green and red) are other accents.
  themeColors = config.lib.theme.nvim.options.colors or { };
  added = lib.removePrefix "#" (themeColors.diag_green or colors.base0B);
  removed = lib.removePrefix "#" (themeColors.diag_red or colors.base08);
  # `amount` of `hex`, saturated 3x, over the background, as red, green and blue. A faint but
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
      blend = background: channel: builtins.floor (background * (1 - amount) + channel * amount + 0.5);
    in
    lib.zipListsWith blend (channels colors.base00) saturated;
  tints = {
    diffAdded = tint 0.1 added;
    diffRemoved = tint 0.1 removed;
    diffAddedDimmed = tint 0.05 added;
    diffRemovedDimmed = tint 0.05 removed;
    diffAddedWord = tint 0.2 added;
    diffRemovedWord = tint 0.2 removed;
  };
  # 256-color palette slots that carry the tints when colors come from the terminal. Dark greens and
  # reds by default, so a terminal that doesn't redefine them still shows a diff.
  tintSlots = {
    diffAdded = 22;
    diffRemoved = 52;
    diffAddedDimmed = 23;
    diffRemovedDimmed = 53;
    diffAddedWord = 28;
    diffRemovedWord = 88;
  };
  followsTerminal = config.lib ? partner; # home/followTerminal.nix
  accent = slot: ansi: if followsTerminal then "ansi:${ansi}" else "#${colors.${slot}}";
  highlight = accent "base0B" "green";
  mode = accent "base0A" "yellow";
  # ANSI mode takes the terminal's (stylix's) colors. Highlights get the theme's accents instead,
  # since limited-palette themes keep ANSI blue, magenta and cyan gray, and diffs its green and red.
  # dark-ansi even for light themes: stylix's ANSI black and white are the theme's background and
  # foreground, which is what dark-ansi assumes; light-ansi paints prompts on "white", the foreground.
  theme = pkgs.writeText "claude-code-stylix-theme.json" (
    builtins.toJSON {
      name = "Stylix";
      base = "dark-ansi";
      overrides = {
        suggestion = highlight;
        permission = highlight;
        remember = highlight;
        ide = highlight;
        planMode = mode;
        autoAccept = mode;
        bashBorder = mode;
      }
      // lib.mapAttrs (
        name: channels:
        if followsTerminal then
          "ansi256(${toString tintSlots.${name}})"
        else
          "rgb(${lib.concatMapStringsSep "," toString channels})"
      ) tints;
    }
  );
in
{
  imports = [ ./claudeCodeBase.nix ];

  # Palette slot -> hex, for the terminals to define (home/rex.nix, home/followTerminal.nix).
  lib.claudeTints = lib.mapAttrs' (
    name: channels:
    lib.nameValuePair (toString tintSlots.${name}) (
      "#" + lib.concatMapStrings (channel: lib.fixedWidthString 2 "0" (lib.toHexString channel)) channels
    )
  ) tints;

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
      name = "claude-code-native-${claude-code.version}";
      paths = [ claude-code ];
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
      model = "opus";
      enableAllProjectMcpServers = false;
      theme = "custom:stylix";

      # Deny rules apply in every permission mode, bypassPermissions included.
      permissions.deny = [
        # History rewrites and force pushes, which lose commits.
        # shortcut: prefix patterns miss combined short flags (`git push -uf`);
        # the CLAUDE.md rule is the backstop.
        "Bash(git push *--force*)"
        "Bash(git push -f*)"
        "Bash(git push * -f*)"
        "Bash(git push *+*)"
        "Bash(git push *--delete*)"
        "Bash(git push -d*)"
        "Bash(git push * -d*)"
        "Bash(git push *--mirror*)"
        "Bash(git commit *--amend*)"
        "Bash(git switch -C*)"
        "Bash(git checkout -B*)"
        "Bash(git branch -M:*)"
        "Bash(git branch -D:*)"
        "Bash(git branch -f:*)"
        "Bash(git reset:*)"
        "Bash(git rebase:*)"
        "Bash(git filter-branch:*)"
        "Bash(git update-ref:*)"
        "Bash(git tag -d:*)"
        "Bash(git reflog expire:*)"
        "Bash(git reflog delete:*)"
        "Bash(git gc:*)"
        "Bash(git prune:*)"

        "Bash(rm:*)"
        "Bash(sudo:*)"

        # Activation is the user's job.
        "Bash(nixos-rebuild:*)"
        "Bash(home-manager:*)"
      ];
    };
  };
}
