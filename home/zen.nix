# Zen's extensions (the app is a cask in system/darwin/zen.nix), as enterprise policies in its
# macOS defaults domain: installed from the pinned firefox-addons xpis and kept installed.
# Check them at about:policies.
{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  addons = inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system};
  forceInstall = addon: {
    name = addon.addonId;
    value = {
      installation_mode = "force_installed";
      install_url = "file://${addon}/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/${addon.addonId}.xpi";
    };
  };
in
{
  programs.aerospace.settings.mode.main.binding.cmd-shift-b =
    "exec-and-forget open -n \"/Applications/Zen.app\"";

  targets.darwin.defaults."app.zen-browser.zen" = {
    EnterprisePoliciesEnabled = true;
    ExtensionSettings = lib.listToAttrs (
      map forceInstall [
        addons.vimium
        addons.proton-pass
      ]
    );
  };

  # Links from other apps open in the last-used window, not the "Little Zen" popup. Zen keeps this
  # toggle (Settings > Links) in each profile's space-routing file rather than in a pref or policy,
  # so set its key in place and keep the user's routes. Zen reads it at startup.
  home.activation.zenExternalLinks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    for profile in "$HOME/Library/Application Support/zen/Profiles"/*/; do
      [ -d "$profile" ] || continue
      file="$profile/zen-space-routing.jsonlz4"
      routing='{}'
      # An unreadable file is skipped, not replaced, so its routes survive.
      [ -f "$file" ] && { routing=$(${lib.getExe pkgs.mozlz4a} -d "$file") || continue; }
      printf %s "$routing" \
        | ${lib.getExe pkgs.jq} -c '.routes //= [] | .defaultRouteExternal = "most-recent-space"' \
        | run ${lib.getExe pkgs.mozlz4a} - "$file"
    done
  '';
}
