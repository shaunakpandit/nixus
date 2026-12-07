# Zen's extensions (the app is a cask in system/profiles/mac.nix), as enterprise policies in its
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
  targets.darwin.defaults."app.zen-browser.zen" = {
    EnterprisePoliciesEnabled = true;
    ExtensionSettings = lib.listToAttrs (
      map forceInstall [
        addons.vimium
        addons.proton-pass
      ]
    );
  };
}
