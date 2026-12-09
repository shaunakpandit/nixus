# Zed's settings and the zsql SQL client extension (packages/zed-db.nix). Zed itself is the
# self-updating app in /Applications, so home-manager installs no package. Settings are merged
# into Zed's settings.json on each switch, so changes made in Zed (like zsql connections) stay.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  zed-db = pkgs.callPackage ../packages/zed-db.nix { };
  dataDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "Library/Application Support/Zed"
    else
      "${config.xdg.dataHome}/zed";
in
{
  programs.zed-editor = {
    enable = true;
    package = null;
    # zsql attaches to the SQL language from the registry's sql extension.
    extensions = [ "sql" ];
    # The Nix-built servers, so the extension skips downloading its own.
    userSettings.lsp.zsql.binary = {
      path = lib.getExe zed-db;
      arguments = [
        "-sqls"
        (lib.getExe pkgs.sqls)
      ];
    };
  };

  # A symlinked directory is what Zed calls a dev extension: loaded as is, never auto-updated.
  home.file."${dataDir}/extensions/installed/zsql".source = "${zed-db}/share/zed-extension";

  # Keep Zed's own theme and fonts; settings from home-manager win over Zed's on every switch.
  stylix.targets.zed.enable = false;
}
