# Thea's PRs and issues in the pickers menu (cmd-shift-enter, home/choose.nix).
{ config, lib, ... }:
let
  inherit (config.lib.choose) choose script;

  # `gh <args>` for the Thea repo, printing "#number title" lines.
  theaList =
    args:
    "${lib.getExe config.programs.gh.package} ${args} -R TheaStudy/Thea --json number,title --jq '.[] | \"#\\(.number) \\(.title)\"'";

  # Thea's open issues and PRs are picked from a cache that the pickers menu refreshes in the
  # background each time it opens, so they open in milliseconds. Listing all ~1000 issues takes
  # ~5.5 s (gh pages 100 per request), so `quick` merges the newest 30 issues and fetches the PRs
  # (~0.5 s, usually done before you've picked from the menu), and `full` replaces the issues,
  # which drops closed ones and picks up renamed ones. A failed fetch leaves the cache as it was.
  theaCache = ''"$HOME/Library/Caches/choose"'';

  refresh = script "thea-refresh" ''
    mkdir -p ${theaCache}
    # Replaces a cache file in one step, so a picker never reads half of one.
    save() {
      temporary=$(mktemp ${theaCache}/.XXXXXX)
      cat > "$temporary"
      mv "$temporary" ${theaCache}/"$1"
    }
    case "$1" in
      quick)
        { prs=$(${theaList "pr list --limit 200"}) && printf '%s' "$prs" | save prs; } &
        if newest=$(${theaList "issue list --limit 30"}); then
          { printf '%s\n' "$newest"; cat ${theaCache}/issues 2>/dev/null || true; } \
            | awk 'NF && !seen[$1]++' | sort -t '#' -k 2,2nr | save issues
        fi
        wait
        ;;
      full)
        all=$(${theaList "issue list --limit 2000"}) && printf '%s' "$all" | save issues
        ;;
    esac
  '';

  # Picks from the "#number title" lines `input` redirects in; `path` is the GitHub URL segment.
  thea =
    name: input: path:
    script name ''
      # -e opens an empty list too (no review requests, say) rather than nothing at all.
      choice=$(${choose} -e -p ${name} ${input}) || exit 0
      [ -n "$choice" ] || exit 0
      number=''${choice%% *}
      open -a Zen "https://github.com/TheaStudy/Thea/${path}/''${number#\#}"
    '';
in
{
  choose = {
    # Never waits on the cache refresh: a pick made before it lands reads the previous cache. Review
    # and my PRs aren't cached: they're fetched fresh on every open (~0.6 s each, in parallel) into
    # pipes on fds 3-4, which the picker exec'd by the menu inherits and reads, waiting only if you
    # picked before they landed.
    onOpen = ''
      ${lib.getExe refresh} quick > /dev/null 2>&1 &
      ${lib.getExe refresh} full > /dev/null 2>&1 &
      exec 3< <(${theaList "pr list --limit 200 --search review-requested:@me"}) \
        4< <(${theaList "pr list --limit 200 --author @me"})
    '';
    pickers = {
      prs = thea "prs" "< ${theaCache}/prs" "pull";
      "review prs" = thea "review-prs" "<&3" "pull";
      "my prs" = thea "my-prs" "<&4" "pull";
      issues = thea "issues" "< ${theaCache}/issues" "issues";
    };
  };
}
