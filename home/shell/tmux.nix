# Shared with the claudebox VM (system/claudebox.nix).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.lib) theme;
  color = slot: config.lib.stylix.colors.withHashtag.${slot};
  # The slots Ghostty paints ANSI cyan and magenta with, so tmux matches the terminal.
  primary = color (theme.ansi."6" or "base0C");
  secondary = color (theme.ansi."5" or "base0E");
  background = color "base00";
  # Opens today's note in ~/notes/daily, starting it with yesterday's unchecked todos. Also bound in
  # Rex (home/rex.nix), so it's a command on PATH rather than a popup script.
  dailyNote = pkgs.writeShellApplication {
    name = "daily-note";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnugrep
    ];
    text = ''
      cd "$HOME/notes/daily"
      filename="$(date +%Y-%m-%d).md"
      if [ ! -f "$filename" ]; then
        printf "# %s\n\n## Todo\n\n" "''${filename%.md}" > "$filename"
        previous="$(printf '%s\n' [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9].md | sort -r | grep -x -A1 "$filename" | tail -n +2)"
        if [ -n "$previous" ]; then
          awk '/^## Todo/ { in_todos = 1; next } /^## / { in_todos = 0 } in_todos && /^- \[ \]/' "$previous" >> "$filename"
        fi
      fi
      exec nvim "$filename"
    '';
  };
  # The main workspace. In Rex it runs the machine's `rex-workspace` when the host defines one
  # (thea: home/work/workspace.nix); anywhere else, such as Ghostty, it's the tmux session.
  tm = pkgs.writeShellApplication {
    name = "tm";
    text = ''
      if [ "''${TERM_PROGRAM:-}" = rex ] && command -v rex-workspace > /dev/null; then
        exec rex-workspace
      fi
      exec tmux new -A -s main -n nvim \; neww -d -S -t main: -n shell \; neww -d -S -t main: -n claude
    '';
  };
in
{
  home.packages = [
    dailyNote
    tm
  ];

  # A running server rereads it, so `rb` and the theme toggle apply without restarting tmux.
  xdg.configFile."tmux/tmux.conf".onChange =
    "${lib.getExe config.programs.tmux.package} source-file ${config.xdg.configHome}/tmux/tmux.conf 2> /dev/null || true";

  programs.tmux = {
    enable = true;
    # Match tmux's built-in defaults where home-manager writes its own.
    terminal = "tmux-256color";
    clock24 = true;
    keyMode = "vi";
    mouse = true;
    prefix = "C-a";
    # Pass terminal focus to panes; Claude Code skips its bell while it thinks it's focused
    focusEvents = true;

    # After stylix's theme, so this status bar replaces its one.
    extraConfig = lib.mkAfter ''
      set -a terminal-features "tmux-256color:RGB"
      set -gq allow-passthrough on
      set -g visual-activity off
      set -wg automatic-rename on
      ${lib.optionalString (config.home.sessionVariables ? FZF_DEFAULT_OPTS) ''
        # Popups and new panes inherit the server's environment, which keeps the fzf colors of the
        # theme tmux started under; reloading this file brings them up to date.
        set-environment -g FZF_DEFAULT_OPTS "${config.home.sessionVariables.FZF_DEFAULT_OPTS}"
      ''}
      ## STATUS BAR:
      set -g status-position top
      set -g status-justify absolute-centre
      set -g status-interval 1
      set -g status-style "bg=default"
      set -g window-status-format "#[fg=${secondary}] #W "
      set -g window-status-current-format "#[fg=${background}#, bg=${primary}] #W "
      # tmux Formats https://github.com/tmux/tmux/wiki/Formats#summary-of-modifiers
      # tmux variables https://man.openbsd.org/tmux#FORMATS
      # directory rendering: https://unix.stackexchange.com/questions/260147/tmux-status-line-and-current-path-format
      set -g status-left "#{?client_prefix,#[fg=${background}#,bg=${primary}] PREFIX , #{?pane_in_mode, #[fg=${background}#,bg=${primary}] COPY , }}#[fg=${secondary}#] #S #{=|-24|…;s|$HOME|~|:pane_current_path} #[fg=${primary}]#{pane_current_command}"
      set -g status-left-length 100
      set -g status-right "#[fg=${secondary}]%Y-%m-%d %R"
      # color of command line
      set -g message-style 'bg=default fg=${primary}'

      ## BINDS:
      # unbind sessions detatch so I dont fatfinger window zap
      unbind d

      # split panes using | and -
      bind | split-window -h
      bind - split-window -v
      unbind '"'
      unbind %
      bind r source-file ~/.config/tmux/tmux.conf
      # https://superuser.com/questions/343572/how-do-i-reorder-tmux-windows
      bind-key -n C-S-h swap-window -t -1\; select-window -t -1
      bind-key -n C-S-l swap-window -t +1\; select-window -t +1

      ## FLOATING WINDOWS:
      set -g popup-style "bg=default, fg=default"
      set -g popup-border-style "bg=default, fg=default"

      # popup for floating terminal
      bind t display-popup -w 75% -h 75% -d "#{pane_current_path}" -E

      bind b display-popup -w 90% -h 90% -E 'nvim +DBUI'

      bind k display-popup -w 75% -h 75% -E daily-note

      bind u display-popup -w 75% -h 75% -d "~/notes/daily" -E "sh -c 'file=\$(fzf --reverse); [ -n \"\$file\" ] && nvim \"\$file\"'"

      bind g display-popup -w 90% -h 90% -d "#{pane_current_path}" -E "lazygit"

      bind j display-popup -w 30% -h 15% -E "tmux list-windows -a -F '#S:#W' \
        | fzf --reverse \
        | xargs -r tmux switch-client -t"

      # Smart pane switching with awareness of Vim splits.
      # See: https://github.com/christoomey/vim-tmux-navigator
      # nvim_active is to detect when nvim is running within a shell see
      # SUFACE_NVIM_IN_SHELL
      is_vim="test '#{@nvim_active}' = '1' || \
          ps -o state= -o comm= -t '#{pane_tty}' \
          | grep -iqE '^[^TXZ ]+ +(\\S+\\/)?g?(view|n?vim?x?)(diff)?$'"

      bind-key -n 'C-h' if-shell "$is_vim" 'send-keys C-h' 'select-pane -L'
      bind-key -n 'C-j' if-shell "$is_vim" 'send-keys C-j' 'select-pane -D'
      bind-key -n 'C-k' if-shell "$is_vim" 'send-keys C-k' 'select-pane -U'
      bind-key -n 'C-l' if-shell "$is_vim" 'send-keys C-l' 'select-pane -R'
      bind-key -n 'C-Space' if-shell "$is_vim" 'send-keys C-Space' 'select-pane -t:.+'

      bind-key -T copy-mode-vi 'C-h' select-pane -L
      bind-key -T copy-mode-vi 'C-j' select-pane -D
      bind-key -T copy-mode-vi 'C-k' select-pane -U
      bind-key -T copy-mode-vi 'C-l' select-pane -R
      bind-key -T copy-mode-vi 'C-\' select-pane -l
      bind-key -T copy-mode-vi 'C-Space' select-pane -t:.+
    '';
  };

  home.shellAliases = {
    tmm = "tmux new -A -s general -n term ';' neww -d -S -t general: -n runtime";
    tmc = "tmux new -A -s sessions -n claude2 ';' neww -d -S -t sessions: -n claude3";
    tmn = "tmux new -A -s notes -n notes";
  };
}
