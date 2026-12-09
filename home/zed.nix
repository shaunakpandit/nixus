# Zed from the zsql fork (packages/zed-zsql.nix: the Database panel, no self-updating). The fork
# runs sqls for SQL completion, pointed at the panel's connection. Settings are merged into Zed's
# settings.json on each switch, so changes made in Zed (like connections saved in the panel) stay.
{
  lib,
  pkgs,
  ...
}:
let
  zed-zsql = pkgs.callPackage ../packages/zed-zsql.nix { };
in
{
  programs.zed-editor = {
    enable = true;
    # The fork ships Zed.app for Apple silicon only; elsewhere Zed is installed by hand.
    package = if pkgs.stdenv.hostPlatform.isDarwin then zed-zsql else null;
    # SQL syntax highlighting, from the registry's sql extension.
    extensions = [ "sql" ];
    # The fork's built-in `zsql` language server is sqls; it doesn't download one. The empty
    # arguments replace zed-db's `-sqls <path>`, which the settings merge would otherwise keep.
    userSettings.lsp.zsql.binary = {
      path = lib.getExe pkgs.sqls;
      arguments = [ ];
    };
  };

  # Keep Zed's own theme and fonts; settings from home-manager win over Zed's on every switch.
  stylix.targets.zed.enable = false;
}
