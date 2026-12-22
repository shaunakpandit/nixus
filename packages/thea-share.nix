# Shares skills, finished scratch output and Claude plugins between the Thea checkouts (home/work/theaShare.nix).
# Links are relative, so they resolve both on the Mac and in Thea's Claude containers.
{
  coreutils,
  linkFarm,
  rsync,
  writeShellApplication,
  writeText,
  plugins,
}:
let
  scratchLayout = writeText "scratch-layout.md" ''
    # Shared scratch

    `scratch/shared/` is one directory that every Thea checkout sees. Save finished work there, and look there for earlier work:

    - `scratch/shared/experiments/<Experiment>/<yyyy-mm-dd>/`: experiment reads and their write-ups.
    - `scratch/shared/logging-analysis/<topic>/`: queries, data and reports from alpha, the analysis copy and the logging database.
    - `scratch/shared/StudyKitMaterials/`: study materials to test with.

    Everything else (screenshots, benchmarks, worktrees, temporary files) stays in this checkout's own `scratch/`.
    Scripts in `scratch/shared/` can't reach the repo through `__DIR__` or `../`, so run them from the repo root and use the working directory.
  '';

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
    updated=$(jq --arg directory "$personal" '.permissions.additionalDirectories |= ((. // []) + [$directory] | unique)' "$settings")
    printf '%s\n' "$updated" > "$settings"
  '';
in
writeShellApplication {
  name = "thea-share";
  runtimeInputs = [
    coreutils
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

    mkdir -p "$personal"/{skills,scratch/{experiments,logging-analysis,StudyKitMaterials}}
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
      for skill in "$personal"/skills/local-*; do
        link "../../../Personal/skills/''${skill##*/}" "$checkout/.claude/skills/''${skill##*/}"
      done
    done

    # Copied, since the containers can't see /nix/store. --checksum: store files all share one timestamp.
    rsync -rLp --checksum --delete --chmod=u+w ${linkFarm "claude-plugins" plugins}/ "$personal/claude-plugins/"
    install -m 644 ${scratchLayout} "$personal/scratch-layout.md"
    install -m 644 ${containerSetup} "$personal/container-setup.sh"
  '';
}
