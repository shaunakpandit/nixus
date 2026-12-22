# choose, a native fuzzy picker, as the macOS counterpart of fuzzel: an app launcher on cmd-space
# (casks included, since Homebrew puts them in /Applications), on cmd-shift-enter a menu of the
# other pickers (System Settings panes, Thea's PRs and issues), and on alt-shift-w/e/r the web searches.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  colors = config.lib.stylix.colors;
  # The colors patch adds -B (solid window background) and -F (text color); choose otherwise takes
  # the system's translucent menu look. Same palette slots as stylix's fuzzel target. The other
  # moves the selection with ctrl-j/k, like fuzzel's bindings in home/fuzzel.nix.
  choose-gui = pkgs.choose-gui.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../packages/choose-stylix-colors.patch
      ../packages/choose-ctrl-jk.patch
    ];
  });
  choose = "${choose-gui}/bin/choose -f '${config.stylix.fonts.monospace.name}' -B ${colors.base00} -F ${colors.base05} -b ${colors.base02} -c ${colors.base0A} -a";

  script =
    name: text:
    pkgs.writeShellApplication {
      inherit name text;
      runtimeInputs = [ pkgs.jq ];
    };

  # Shows the names of `entries` and runs `command` on the value of the one picked.
  menu = prompt: entries: command: ''
    values=(${lib.escapeShellArgs (lib.attrValues entries)})
    index=$(printf '%s\n' ${lib.escapeShellArgs (lib.attrNames entries)} | ${choose} -i -p ${prompt}) || exit 0
    [ "$index" -ge 0 ] || exit 0
    ${command} "''${values[$index]}"
  '';

  launch = script "launch" ''
    # Depth 2 reaches /Applications/Nix Apps, ~/Applications/Home Manager Apps and /System/Applications/Utilities.
    app=$({ find /Applications /System/Applications "$HOME/Applications" -maxdepth 2 -name '*.app' -prune 2>/dev/null || true; } \
      | sed 's|.*/||; s|\.app$||' | sort -u | ${choose} -p apps) || exit 0
    open -a "$app"
  '';

  search =
    name: url:
    script name ''
      query=$(${choose} -e -m -p ${name} < /dev/null) || exit 0
      open "${url}$(printf %s "$query" | jq -sRr @uri)"
    '';

  # Bundle ids from /System/Library/ExtensionKit/Extensions/*.appex; their own names are unreadable.
  settingsPanes = lib.mapAttrs (_name: id: "x-apple.systempreferences:${id}") {
    "About" = "com.apple.SystemProfiler.AboutExtension";
    "Accessibility" = "com.apple.Accessibility-Settings.extension";
    "AirDrop & Handoff" = "com.apple.AirDrop-Handoff-Settings.extension";
    "Appearance" = "com.apple.Appearance-Settings.extension";
    "Apple Account" = "com.apple.systempreferences.AppleIDSettings";
    "Battery" = "com.apple.Battery-Settings.extension";
    "Bluetooth" = "com.apple.BluetoothSettings";
    "Control Center" = "com.apple.ControlCenter-Settings.extension";
    "Date & Time" = "com.apple.Date-Time-Settings.extension";
    "Desktop & Dock" = "com.apple.Desktop-Settings.extension";
    "Displays" = "com.apple.Displays-Settings.extension";
    "Focus" = "com.apple.Focus-Settings.extension";
    "General" = "com.apple.systempreferences.GeneralSettings";
    "Internet Accounts" = "com.apple.Internet-Accounts-Settings.extension";
    "Keyboard" = "com.apple.Keyboard-Settings.extension";
    "Language & Region" = "com.apple.Localization-Settings.extension";
    "Lock Screen" = "com.apple.Lock-Screen-Settings.extension";
    "Login Items" = "com.apple.LoginItems-Settings.extension";
    "Mouse" = "com.apple.Mouse-Settings.extension";
    "Network" = "com.apple.Network-Settings.extension";
    "Notifications" = "com.apple.Notifications-Settings.extension";
    "Printers & Scanners" = "com.apple.Print-Scan-Settings.extension";
    "Privacy & Security" = "com.apple.settings.PrivacySecurity.extension";
    "Screen Time" = "com.apple.Screen-Time-Settings.extension";
    "Sharing" = "com.apple.Sharing-Settings.extension";
    "Software Update" = "com.apple.Software-Update-Settings.extension";
    "Sound" = "com.apple.Sound-Settings.extension";
    "Spotlight" = "com.apple.Spotlight-Settings.extension";
    "Storage" = "com.apple.settings.Storage";
    "Time Machine" = "com.apple.Time-Machine-Settings.extension";
    "Touch ID & Password" = "com.apple.Touch-ID-Settings.extension";
    "Trackpad" = "com.apple.Trackpad-Settings.extension";
    "Users & Groups" = "com.apple.Users-Groups-Settings.extension";
    "VPN" = "com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension";
    "Wallpaper" = "com.apple.Wallpaper-Settings.extension";
    "Wi-Fi" = "com.apple.wifi-settings-extension";
  };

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

  searches = lib.mapAttrs (_name: lib.getExe) {
    google = search "google" "https://google.com/search?q=";
    nix-options = search "nix-options" "https://search.nixos.org/options?channel=unstable&query=";
    homemanager-options = search "homemanager-options" "https://home-manager-options.extranix.com/?release=master&query=";
  };

  pick = script "pick" (
    # Never waits on the cache refresh: a pick made before it lands reads the previous cache. Review
    # and my PRs aren't cached: they're fetched fresh on every open (~0.6 s each, in parallel) into
    # pipes on fds 3-4, which the picker exec'd below inherits and reads, waiting only if you picked
    # before they landed.
    ''
      ${lib.getExe refresh} quick > /dev/null 2>&1 &
      ${lib.getExe refresh} full > /dev/null 2>&1 &
      exec 3< <(${theaList "pr list --limit 200 --search review-requested:@me"}) \
        4< <(${theaList "pr list --limit 200 --author @me"})
    ''
    + menu "pickers" (lib.mapAttrs (_name: lib.getExe) {
      settings = script "settings" (menu "settings" settingsPanes "open");
      prs = thea "prs" "< ${theaCache}/prs" "pull";
      "review prs" = thea "review-prs" "<&3" "pull";
      "my prs" = thea "my-prs" "<&4" "pull";
      issues = thea "issues" "< ${theaCache}/issues" "issues";
    }) "exec"
  );
in
{
  home.packages = [
    launch
    pick
  ];

  programs.aerospace.settings.mode.main.binding = {
    cmd-space = "exec-and-forget ${lib.getExe launch}";
    cmd-shift-enter = "exec-and-forget ${lib.getExe pick}";
    alt-shift-w = "exec-and-forget ${searches.google}";
    alt-shift-e = "exec-and-forget ${searches.nix-options}";
    alt-shift-r = "exec-and-forget ${searches.homemanager-options}";
  };

  # Frees cmd-space from Spotlight (hotkey 64). -dict-add keeps the other customized system shortcuts,
  # which writing the whole AppleSymbolicHotKeys dict through targets.darwin.defaults would wipe.
  home.activation.spotlightHotkey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run /usr/bin/defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys \
      -dict-add 64 '<dict><key>enabled</key><false/></dict>'
    run /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
  '';
}
