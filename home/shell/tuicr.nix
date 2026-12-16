# tuicr (tuicr.dev): review diffs in the terminal. Stylix has no tuicr target, so this builds one from the palette.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  colors = config.lib.stylix.colors;
  c = colors.withHashtag;
  # tuicr's ProjectDirs data dir, which holds its saved reviews.
  data =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/tuicr"
    else
      "${config.xdg.dataHome}/tuicr";
  # Diff line backgrounds: an accent faded into the background, like GitHub's red and green rows.
  tint =
    accent:
    "#"
    +
      lib.concatMapStrings
        (
          channel:
          let
            value = name: lib.toInt colors."${name}-rgb-${channel}";
            mixed = builtins.floor (value "base00" * 0.8 + value accent * 0.2 + 0.5);
          in
          lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString mixed))
        )
        [
          "r"
          "g"
          "b"
        ];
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
      theme = "stylix";
      # The first type is the default; listing tuicr's built-in untyped `none` first keeps plain comments the default.
      # Definitions go in the legend of the markdown handed to an agent.
      comment_types = [
        { id = "none"; }
        {
          id = "question";
          definition = "answer the question, change nothing";
          color = c.base0E;
        }
        {
          id = "todo";
          definition = "a change that must be made";
          color = c.base08;
        }
      ];
    };
    themes.stylix = (pkgs.formats.toml { }).generate "tuicr-stylix.toml" {
      panel_bg = c.base00;
      bg_highlight = c.base02;
      fg_primary = c.base05;
      fg_secondary = c.base04;
      fg_dim = c.base03;

      diff_add = c.base0B;
      diff_add_bg = tint "base0B";
      diff_del = c.base08;
      diff_del_bg = tint "base08";
      diff_context = c.base05;
      diff_hunk_header = c.base0D;
      expanded_context_fg = c.base03;
      syntax_add_bg = tint "base0B";
      syntax_del_bg = tint "base08";
      # stylix's bat theme, so code is highlighted in the palette too.
      syntax_theme = "${config.programs.bat.themes.base16-stylix.src}";

      file_added = c.base0B;
      file_modified = c.base0A;
      file_deleted = c.base08;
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
