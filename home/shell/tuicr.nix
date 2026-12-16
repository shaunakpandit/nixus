# tuicr (tuicr.dev): review diffs in the terminal. Stylix has no tuicr target, so this builds one from the palette.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  c = config.lib.stylix.colors.withHashtag;
  followsTerminal = config.lib ? partner; # home/followTerminal.nix
  # tuicr's ProjectDirs data dir, which holds its saved reviews.
  data =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/tuicr"
    else
      "${config.xdg.dataHome}/tuicr";
  # Fixed green and red: many themes' base0B and base08 are other accents (purples in the proton ones).
  # tuicr marks changed words by moving the line's background 30% toward `add` or `delete`, so brighter
  # ones there would wash out the text.
  diff =
    {
      dark = {
        add = "#2ea043";
        addBackground = "#0d2a15";
        delete = "#e5484d";
        deleteBackground = "#331214";
      };
      light = {
        add = "#1a7f37";
        addBackground = "#c4efc9";
        delete = "#cf222e";
        deleteBackground = "#f8d4d4";
      };
    }
    .${config.stylix.polarity};
  # stylix's bat theme, so code is highlighted in the palette too, with comments (base03) brightened:
  # they would vanish on the diff backgrounds.
  syntaxTheme = pkgs.runCommand "tuicr-stylix.tmTheme" { } ''
    sed 's/${c.base03}/${c.base04}/g' ${config.programs.bat.themes.base16-stylix.src} > $out
  '';
in
{
  # Lets Claude open tuicr in a Rex or tmux pane to review its changes, then read your comments back.
  # From the package's own source, so it always matches the installed binary.
  programs.claude-code.skills.tuicr = "${config.programs.tuicr.package.src}/skills/tuicr";
  programs.claude-code.settings = {
    # The skill polls these while you review; both only read reviews.
    permissions.allow = [
      "Bash(tuicr review list:*)"
      "Bash(tuicr review comments:*)"
    ];
    # Every tuicr command, even `review list`, writes under its data dir, so the sandbox must allow it.
    sandbox.filesystem.allowWrite = [ data ];
    # The wrappers split a tmux pane or Rex block, whose sockets the sandbox blocks; each run still asks first.
    # One entry per script: a pattern only matches `<command> *`, not a wildcard inside the name.
    sandbox.excludedCommands =
      map (wrapper: "${config.programs.claude-code.configDir}/skills/tuicr/tuicr-wrapper${wrapper}.sh *")
        [
          ""
          "-rex"
          "-zellij"
          "-cmux"
          "-herdr"
        ];
  };
  # The sandbox can only open up a directory that exists.
  systemd.user.tmpfiles.rules = lib.mkIf pkgs.stdenv.hostPlatform.isLinux [ "d ${data} - - - -" ];

  programs.tuicr = {
    enable = true;
    settings = {
      # Set, it would override the theme per background.
      theme = lib.mkIf (!followsTerminal) "stylix";
      # The first type is the default; listing tuicr's built-in untyped `none` first keeps plain comments the default.
      # Definitions go in the legend of the markdown handed to an agent.
      comment_types = [
        { id = "none"; }
        {
          id = "question";
          definition = "answer the question, change nothing";
          color = if followsTerminal then "magenta" else c.base0E;
        }
        {
          id = "todo";
          definition = "a change that must be made";
          color = if followsTerminal then "red" else c.base08;
        }
      ];
    };
    themes.stylix = (pkgs.formats.toml { }).generate "tuicr-stylix.toml" {
      panel_bg = c.base00;
      bg_highlight = c.base02;
      fg_primary = c.base05;
      fg_secondary = c.base04;
      fg_dim = c.base03;

      diff_add = diff.add;
      diff_add_bg = diff.addBackground;
      diff_del = diff.delete;
      diff_del_bg = diff.deleteBackground;
      diff_context = c.base05;
      diff_hunk_header = c.base0D;
      expanded_context_fg = c.base03;
      syntax_add_bg = diff.addBackground;
      syntax_del_bg = diff.deleteBackground;
      syntax_theme = "${syntaxTheme}";

      file_added = diff.add;
      file_modified = c.base0A;
      file_deleted = diff.delete;
      file_renamed = c.base0E;
      reviewed = c.base0B;
      pending = c.base0A;

      comment_note = c.base0D;
      comment_suggestion = c.base0C;
      comment_issue = c.base08;
      comment_praise = c.base0B;

      border_focused = c.base0D;
      border_unfocused = c.base02;
      status_bar_bg = c.base01;
      cursor_color = c.base0A;
      cursor_line_bg = c.base01;
      branch_name = c.base0E;
      help_indicator = c.base04;

      message_info_fg = c.base00;
      message_info_bg = c.base0D;
      message_warning_fg = c.base00;
      message_warning_bg = c.base0A;
      message_error_fg = c.base00;
      message_error_bg = c.base08;
      update_badge_fg = c.base00;
      update_badge_bg = c.base0A;
      mode_fg = c.base00;
      mode_bg = c.base0D;
    };
  };
}
