# Zed from the zsql fork (packages/zed-zsql.nix: the Database panel, no self-updating). The fork
# runs sqls for SQL completion, pointed at the panel's connection. Settings are merged into Zed's
# settings.json on each switch, so changes made in Zed (like connections saved in the panel) stay.
# Stylix's zed target sets the theme and fonts.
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
    # No usage events or hang reports to zed.dev (both on by default), and no crash reports.
    userSettings.telemetry = {
      metrics = false;
      diagnostics = false;
    };
    # The fork's built-in `zsql` language server is sqls; it doesn't download one. The empty
    # arguments replace zed-db's `-sqls <path>`, which the settings merge would otherwise keep.
    userSettings.lsp.zsql.binary = {
      path = lib.getExe pkgs.sqls;
      arguments = [ ];
    };

    # keymap.json is written from here only; a binding added in Zed's keymap editor won't save.
    mutableUserKeymaps = false;
    # User bindings win over Zed's and vim's defaults in the same context.
    userKeymaps = [
      {
        context = "Workspace && vim_mode != insert";
        bindings."f f" = "file_finder::Toggle";
      }
      {
        context = "Editor && vim_mode == insert";
        bindings."j k" = "vim::NormalBefore";
      }
      {
        context = "Editor && vim_mode == normal";
        bindings = {
          "W W" = "workspace::Save";
          "shift-h" = "vim::GoToPreviousTab";
          "shift-l" = "vim::GoToTab";
          "b d" = "pane::CloseActiveItem";
          "ctrl--" = "workspace::NewTerminal";
          "ctrl-h" = "workspace::ActivatePaneLeft";
          "ctrl-j" = "workspace::ActivatePaneDown";
          "ctrl-k" = "workspace::ActivatePaneUp";
          "ctrl-l" = "workspace::ActivatePaneRight";
        };
      }
      # ctrl-l from the rightmost pane lands in a dock; these lead back out.
      {
        context = "(ProjectPanel && not_editing) || DatabasePanel";
        bindings = {
          "ctrl-h" = "workspace::ActivatePaneLeft";
          "ctrl-j" = "workspace::ActivatePaneDown";
          "ctrl-k" = "workspace::ActivatePaneUp";
          "ctrl-l" = "workspace::ActivatePaneRight";
        };
      }
      # The completion menu (and code actions), in place of insert mode's ctrl-k digraph.
      {
        context = "Editor && (showing_code_actions || showing_completions)";
        bindings = {
          "ctrl-j" = "editor::ContextMenuNext";
          "ctrl-k" = "editor::ContextMenuPrevious";
        };
      }
      {
        context = "Editor && showing_completions";
        bindings."ctrl-n" = "editor::ConfirmCompletion";
      }
      # Every picker: file finder, command palette, symbol search, the Database panel's lists.
      {
        context = "Picker > Editor";
        bindings = {
          "ctrl-j" = "menu::SelectNext";
          "ctrl-k" = "menu::SelectPrevious";
        };
      }
    ];
  };
}
