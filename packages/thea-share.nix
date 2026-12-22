# Shares skills, finished scratch output and Claude plugins between the Thea checkouts (home/work/theaShare.nix).
# Links are relative, so they resolve both on the Mac and in Thea's Claude containers.
{
  coreutils,
  gnugrep,
  lib,
  linkFarm,
  rsync,
  writeShellApplication,
  writeText,
  plugins,
  gitUser,
}:
let
  scratchLayout = writeText "scratch-layout.md" ''
    # Shared scratch

    `scratch/shared/` is one directory that every Thea checkout sees. This refines the repo's CLAUDE.md, which sends all outputs to `scratch/`: for the kinds of work below, save finished output in `scratch/shared/` instead, and look there for earlier work.

    - `scratch/shared/experiments/<Experiment>/<yyyy-mm-dd>/`: experiment reads and their write-ups.
    - `scratch/shared/logging-analysis/<topic>/`: queries, data and reports from alpha, the analysis copy and the logging database.
    - `scratch/shared/benchmarks/<Benchmark>/<yyyy-mm-dd>/`: results, metrics and reports of finished benchmark runs. The runners write to `scratch/<Benchmark>/`, so copy a run's files here once it finishes. Copy, don't move: later runs reuse what is in the runner's folder.
    - `scratch/shared/StudyKitMaterials/`: study materials to test with.

    Everything else (screenshots, benchmarks in progress, worktrees, temporary files) stays in this checkout's own `scratch/`.
    Scripts in `scratch/shared/` can't reach the repo through `__DIR__` or `../`, so run them from the repo root and use the working directory.
  '';

  # Claude reads it after the team's CLAUDE.md. Copied into each checkout: a link out of the repo may need approval to load.
  claudeLocal = writeText "CLAUDE.local.md" ''
    # Personal overrides

    <!-- Written by nixus (packages/thea-share.nix); changes here are overwritten. -->

    This replaces the "Never run `git commit` or `git push`" rule in this repo's CLAUDE.md, on the developer's Mac and in the Claude container. No hook blocks either command.

    - You may create branches, commit, push feature branches, and open or comment on pull requests with `gh`.
    - Never commit or push directly to `main` or a `prod*` branch, and never merge a pull request.
    - Never force-push or rewrite history: no `commit --amend`, `rebase` or `reset`.
  '';

  # The containers have no git identity or GitHub login of their own; gh's login persists in their ~/.claude volume.
  gitConfig = writeText "gitconfig" (
    lib.generators.toGitINI {
      user = gitUser;
      push.autoSetupRemote = true;
      credential."https://github.com".helper = "!gh auth git-credential";
    }
  );

  containerSetup = writeText "container-setup.sh" ''
    #!/bin/bash
    # Written by nixus. Run once in any of Thea's Claude containers (they share ~/.claude), and again after adding a plugin to nixus.
    set -euo pipefail

    personal=$(dirname "$(realpath "$0")")
    claude=''${CLAUDE_CONFIG_DIR:-$HOME/.claude}
    settings=$claude/settings.json

    mkdir -p "$claude"/{skills,rules}
    ln -sfn "$personal"/claude-plugins/* "$claude/skills/"
    ln -sfn "$personal/scratch-layout.md" "$claude/rules/"

    # Writes through the links land here, outside the project, so Claude would prompt for each.
    [ -s "$settings" ] || echo '{}' > "$settings"
    updated=$(jq --arg directory "$personal" '.permissions.additionalDirectories |= ((. // []) + [$directory] | unique)
      | .env.GIT_CONFIG_GLOBAL = $directory + "/gitconfig"' "$settings")
    printf '%s\n' "$updated" > "$settings"
  '';
in
writeShellApplication {
  name = "thea-share";
  runtimeInputs = [
    coreutils
    gnugrep
    rsync
  ];
  text = ''
    shopt -s nullglob
    github=$HOME/GitHub
    personal=$github/Personal

    link() {
      local target=$1 path=$2
      if [[ -e $path && ! -L $path ]]; then
        echo "thea-share: $path isn't a link, so it was left alone; merge it into $personal by hand" >&2
      else
        ln -sfT "$target" "$path"
      fi
    }

    checkouts=()
    for checkout in "$github"/{Thea,ClaudeThea/Thea,ClaudeThea/Thea2}; do
      if [[ -d $checkout ]]; then checkouts+=("$checkout"); fi
    done

    mkdir -p "$personal"/{skills,scratch/{experiments,logging-analysis,benchmarks,StudyKitMaterials}}
    # Thea's claude/start.ps1 mounts each checkout's sibling Personal directory at /workspace/Personal.
    if [[ -d $github/ClaudeThea ]]; then link ../Personal "$github/ClaudeThea/Personal"; fi

    # A new skill starts out in one checkout: adopt it, then link it everywhere.
    for checkout in "''${checkouts[@]}"; do
      for skill in "$checkout"/.claude/skills/local-*; do
        if [[ ! -L $skill && ! -e $personal/skills/''${skill##*/} ]]; then mv "$skill" "$personal/skills/"; fi
      done
    done
    for checkout in "''${checkouts[@]}"; do
      mkdir -p "$checkout"/{scratch,.claude/skills}
      link ../../Personal/scratch "$checkout/scratch/shared"
      if [[ ! -e $checkout/CLAUDE.local.md ]] || grep -q "Written by nixus" "$checkout/CLAUDE.local.md"; then
        install -m 644 ${claudeLocal} "$checkout/CLAUDE.local.md"
      else
        echo "thea-share: $checkout/CLAUDE.local.md is your own, so it was left alone" >&2
      fi
      # Thea's .gitignore doesn't cover it.
      exclude=$checkout/.git/info/exclude
      if [[ -d ''${exclude%/*} ]] && ! grep -qsxF /CLAUDE.local.md "$exclude"; then echo /CLAUDE.local.md >> "$exclude"; fi
      for skill in "$personal"/skills/local-*; do
        link "../../../Personal/skills/''${skill##*/}" "$checkout/.claude/skills/''${skill##*/}"
      done
    done

    # Copied, since the containers can't see /nix/store. --checksum: store files all share one timestamp.
    rsync -rLp --checksum --delete --chmod=u+w ${linkFarm "claude-plugins" plugins}/ "$personal/claude-plugins/"
    install -m 644 ${scratchLayout} "$personal/scratch-layout.md"
    install -m 644 ${gitConfig} "$personal/gitconfig"
    install -m 644 ${containerSetup} "$personal/container-setup.sh"
  '';
}
