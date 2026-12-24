# Rex (superlogical.com/rex): the rex CLI, terminfo, ssh guard, and the tmux + Ghostty setup redone in
# Rex: home/shell/tmux.nix's keys and popups, and on the Mac, stylix's colors and font as Ghostty shows them.
# The Mac app reads this init.lua for its keys; iOS runs keys on the server that owns the session, so servers get it too.
# Servers also run system/rex.nix.
{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:
let
  ghostty = config.programs.ghostty;

  hex = value: lib.removePrefix "#" (lib.head (lib.toList value));
  # Rex stores colors as sRGB fractions.
  channels = red: green: blue: {
    alpha = 1;
    colorSpace = "srgb";
    red = red / 255.0;
    green = green / 255.0;
    blue = blue / 255.0;
  };
  rgb =
    value:
    let
      channel = offset: lib.fromHexString (builtins.substring offset 2 (hex value));
    in
    channels (channel 0) (channel 2) (channel 4);
  # Colors 16-255: xterm's standard 6x6x6 cube and gray ramp, as Rex fills them in for an imported theme.
  extendedPalette = lib.genAttrs (map toString (lib.range 16 255)) (
    name:
    let
      index = lib.toInt name;
      cube = number: builtins.elemAt [ 0 95 135 175 215 255 ] (lib.mod number 6);
      gray = 8 + (index - 232) * 10;
    in
    if index >= 232 then
      channels gray gray gray
    else
      channels (cube ((index - 16) / 36)) (cube ((index - 16) / 6)) (cube (index - 16))
  );
  # Fixed per polarity, so Rex's dark and light theme settings keep pointing at them across rebuilds.
  themeId =
    polarity:
    {
      dark = "custom-5A71C0DE-0000-4000-8000-000000000001";
      light = "custom-5A71C0DE-0000-4000-8000-000000000002";
    }
    .${polarity};
  # The record Rex writes to Workspace.customThemes when it imports a Ghostty theme file, from a
  # home-manager config's stylix Ghostty theme plus the cursor and ANSI overrides home/ghostty.nix adds.
  customTheme =
    styled:
    let
      inherit (styled.lib) theme;
      colors = styled.lib.stylix.colors.withHashtag;
      stylixTheme = styled.programs.ghostty.themes.stylix;
      ghosttyColors = stylixTheme // theme.ghostty;
      inherit (styled.stylix) polarity;
    in
    {
      id = themeId polarity;
      name = "stylix-${polarity}";
      appearance = polarity;
      createdAt = 0;
      source.ghosttyFile.fileName = "stylix-${polarity}";
      palette = {
        ansi = map (
          entry:
          let
            index = lib.head (lib.splitString "=" entry);
          in
          rgb (
            if theme.ansi ? ${index} then
              colors.${theme.ansi.${index}}
            else
              lib.last (lib.splitString "=" entry)
          )
        ) stylixTheme.palette;
        background = rgb ghosttyColors.background;
        foreground = rgb ghosttyColors.foreground;
        cursor = rgb ghosttyColors.cursor-color;
        cursorText = rgb (ghosttyColors.cursor-text or ghosttyColors.background);
        selectionBackground = rgb ghosttyColors.selection-background;
        selectionForeground = rgb ghosttyColors.selection-foreground;
        # With the diff tints Claude Code's theme looks up (home/shell/claudeCodeHost.nix).
        paletteBase = extendedPalette // lib.mapAttrs (_: rgb) styled.lib.claudeTints;
        paletteOverrides = { };
        paletteGenerate = false;
        paletteHarmonious = false;
      };
    };
  # var.theme and its dark/light partner (home/followTerminal.nix), so Rex switches with the system
  # appearance the way the bar's toggle switches on Linux (home/themeToggle.nix).
  customThemes = pkgs.writeText "rex-custom-themes.json" (
    builtins.toJSON (
      map customTheme [
        config
        config.lib.partner
      ]
    )
  );
  ghosttySetting = name: lib.head (lib.toList ghostty.settings.${name});
in
{
  imports = [ inputs.rex.homeManagerModules.default ];

  programs.rex = {
    enable = true;
    config = ''
      local shell = "com.superlogical.terminal.shell"
      local terminal = "com.superlogical.terminal"

      -- The program in front of a pane, such as nvim; an empty table for a non-terminal block.
      local function foreground(ctx)
        local process = rex.block.call(terminal, "process", { block_id = ctx.block_id })
        return process and process.foreground or {}
      end

      ---- Prefix keys, as in home/shell/tmux.nix (C-a). Rex has no default prefix.
      rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
      rex.bind("ctrl+a>c", "client.tab.new")
      rex.bind("ctrl+a>n", "client.tab.next")
      rex.bind("ctrl+a>p", "client.tab.previous")
      rex.bind("ctrl+a>,", "client.tab.rename")
      rex.bind("ctrl+a>shift+7", "client.tab.close")
      rex.bind("ctrl+a>shift+4", "session.rename")
      rex.bind("ctrl+a>k", "session.switch")
      rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
      rex.bind("ctrl+a>-", "pane.split", { direction = "down" })
      rex.bind("ctrl+a>z", "pane.zoom")
      rex.bind("ctrl+a>x", "pane.close")
      rex.bind("ctrl+a>o", "pane.focus_next")
      rex.bind("ctrl+a>;", "pane.focus_previous")
      rex.bind("ctrl+a>shift+1", "pane.move_to_new_tab")
      rex.bind("ctrl+a>shift+[", "pane.move", { direction = "left" })
      rex.bind("ctrl+a>shift+]", "pane.move", { direction = "right" })
      rex.bind("ctrl+a>[", "pane.copy_mode.enter")
      rex.bind("ctrl+a>]", "pane.paste")
      rex.bind("ctrl+a>r", "client.config.reload")
      -- tmux counts windows from 0, Rex tabs from 1.
      for number = 0, 9 do
        rex.bind("ctrl+a>" .. number, "client.tab.goto", { index = number + 1 })
      end

      -- Moves the pane toward hjkl (AeroSpace keeps cmd+shift+hjkl for moving windows).
      rex.bind("cmd+ctrl+h", "pane.move", { direction = "left" })
      rex.bind("cmd+ctrl+j", "pane.move", { direction = "down" })
      rex.bind("cmd+ctrl+k", "pane.move", { direction = "up" })
      rex.bind("cmd+ctrl+l", "pane.move", { direction = "right" })
      -- Adding shift splits that way instead.
      rex.bind("cmd+ctrl+shift+h", "pane.split", { direction = "left" })
      rex.bind("cmd+ctrl+shift+j", "pane.split", { direction = "down" })
      rex.bind("cmd+ctrl+shift+k", "pane.split", { direction = "up" })
      rex.bind("cmd+ctrl+shift+l", "pane.split", { direction = "right" })

      -- zsh's fzf file picker moves to alt+t for this (home/shell/shell.nix).
      rex.bind("ctrl+t", "client.tab.new")

      -- tmux swap-window -1/+1
      rex.bind("ctrl+shift+h", "client.tab.move.backward")
      rex.bind("ctrl+shift+l", "client.tab.move.forward")

      ---- Resizing: C-a C-arrow resizes, then arrows or hjkl keep resizing (shift for bigger steps)
      ---- until Escape or Return, like tmux's repeatable resize keys.
      rex.mode("resize", { exclusive = true })
      for key, direction in pairs({ left = "left", right = "right", up = "up", down = "down",
                                    h = "left", j = "down", k = "up", l = "right" }) do
        rex.bind("resize/" .. key, "pane.resize", { direction = direction })
        rex.bind("resize/shift+" .. key, "pane.resize", { direction = direction, amount = 15 })
      end
      rex.bind("resize/=", "pane.balance")
      rex.bind("resize/enter", "client.mode.exit")
      rex.action{
        name = "resize_repeat",
        title = "Resize Pane, Then Keep Resizing",
        category = "Panes",
        args = { direction = "string" },
        run = function(ctx, args)
          rex.client.queue("pane.resize", { direction = args.direction })
          rex.client.queue("client.mode.enter", { name = "resize" })
        end,
      }
      for _, direction in ipairs({ "left", "right", "up", "down" }) do
        rex.bind("ctrl+a>ctrl+" .. direction, "resize_repeat", { direction = direction })
      end

      ---- Pane navigation shared with nvim (vim-tmux-navigator): ctrl+hjkl moves between panes unless
      ---- the pane's program wants the key. nvim moves to Rex's next pane past its last window
      ---- (home/nvim/plugins.nix). tmux keeps its own navigation, and fzf its ctrl+j/k.
      local function wants_ctrl_keys(name)
        name = (name or ""):match("[^/]*$"):lower():gsub("^%.", ""):gsub("%-wrapped$", "")
        return name == "tmux" or name == "fzf" or name:match("^g?view$") ~= nil
          or name:match("^g?n?vim?x?$") ~= nil or name:match("^g?n?vim?x?diff$") ~= nil
      end
      local function navigate(key, direction)
        rex.bind(key, function(ctx)
          if wants_ctrl_keys(foreground(ctx).name) then return false end
          -- tmux's select-pane wraps at the edge.
          if direction == "next" then
            rex.session.focus_next_pane{ wrap = true }
          else
            rex.session.focus_direction{ direction = direction, wrap = true }
          end
          return true
        end)
      end
      navigate("ctrl+h", "left")
      navigate("ctrl+j", "down")
      navigate("ctrl+k", "up")
      navigate("ctrl+l", "right")
      navigate("ctrl+space", "next")

      ---- Floating windows, tmux's display-popups. A popup closes when its program exits.
      ---- Commands are names on PATH, not store paths, so popups also work in sessions on other hosts.
      local function popup(name, title, key, size, command, in_pane_directory)
        rex.action{
          name = name,
          title = title,
          category = "Popups",
          run = function(ctx)
            local offset = (1 - size) / 2
            local _, err = rex.session.new_layer{
              bounds = { offset, offset, size, size },
              focus = true,
              layout = rex.layout.block{
                flavor = shell,
                options = { command = command, cwd = in_pane_directory and foreground(ctx).cwd or nil },
              },
            }
            if err ~= nil then error(err, 0) end
          end,
        }
        rex.bind("ctrl+a>" .. key, name)
      end
      popup("popup_shell", "Popup: Shell", "t", 0.75, nil, true)
      popup("popup_dbui", "Popup: Database UI", "b", 0.9, { "nvim", "+DBUI" })
      popup("popup_daily_note", "Popup: Today's Note", "d", 0.75, { "daily-note" })
      popup("popup_notes", "Popup: Find a Daily Note", "u", 0.75, { "sh", "-c",
        'cd "$HOME/notes/daily" && file=$(fzf --reverse) && exec nvim "$file"' })
      popup("popup_lazygit", "Popup: lazygit", "g", 0.9, { "lazygit" }, true)

      ---- Sessions and tabs.
      local function sessions()
        local list, err = rex.call("session.list")
        if err ~= nil then error(err, 0) end
        return list.sessions or {}
      end

      -- tmux's `C-a j` (fzf over every session:window) in Rex's own palette.
      rex.action{
        name = "window_picker",
        title = "Go to Tab in Any Session…",
        category = "Sessions",
        run = function(ctx)
          local items = {}
          for _, session in ipairs(sessions()) do
            local view = rex.session.view{ session_id = session.session_id }
            for _, window in ipairs(view and view.windows or {}) do
              table.insert(items, {
                id = session.session_id .. " " .. window.window_id,
                title = (session.label or "?") .. ":" .. (window.label or "?"),
                icon = "terminal",
              })
            end
          end
          local choice = rex.ui.pick{ title = "Go to tab", placeholder = "session:tab", items = items }
          if choice == nil then return end
          local session_id, window_id = choice:match("^(%S+) (%S+)$")
          rex.client.queue("session.select", { session_id = session_id, window_id = window_id })
        end,
      }
      rex.bind("ctrl+a>j", "window_picker")
      rex.bind("ctrl+a>w", "window_picker")
    '';
  };

  # Rex's docs, changelog and Discord discussions, for Claude. Sign in with Discord through /mcp.
  # Not named rex, so Claude doesn't take it for the CLI.
  programs.claude-code.mcpServers.superlogical = {
    type = "http";
    url = "https://www.superlogical.com/rex/community-mcp";
  };

  # A running server rereads init.lua only when told to. Without --autostart=false, this starts a server when
  # none runs, and that one takes the socket before rex.service, which adds the tailnet listener, can start.
  xdg.configFile."rex/init.lua".onChange =
    "${lib.getExe config.programs.rex.package} --autostart=false config reload > /dev/null 2>&1 || true";

  # Rex for Mac keeps its appearance in its preferences, not init.lua: here from stylix by way of its
  # Ghostty target, so Rex looks like Ghostty and follows var.theme and var.font. Rex reads these
  # when it starts. `defaults import` merges, so Rex's other preferences stay.
  targets.darwin.defaults."com.superlogical.rex" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    "Workspace.darkThemeID" = themeId "dark";
    "Workspace.lightThemeID" = themeId "light";
    "Workspace.terminalFontName" = config.stylix.fonts.monospace.name;
    "Workspace.terminalFontPointSize" = ghosttySetting "font-size";
    "Workspace.terminalPaddingX" = ghosttySetting "window-padding-x";
    "Workspace.terminalPaddingY" = ghosttySetting "window-padding-y";
    # Ghostty's window-padding-color = extend
    "Workspace.terminalPaddingColor" = "extend-always";
    "Workspace.tabBarEdge" = "bottom";
    # Always shown: hidden, it takes the tab bar and so every tab's name with it.
    "Workspace.toolbarBehavior" = "alwaysShow";
    # Pane headers only while the pointer is over the pane; Rex stores both keys for this.
    "Workspace.paneHeaderVisibility" = "onHover";
    "Workspace.showsPaneHeaders" = false;
    "Workspace.focusFollowsMouse" = true;
    # Focus shows as an outline instead of fading the other panes. Cyan is the ANSI slot tmux's
    # status bar highlights with (primary in home/shell/tmux.nix), so it follows the theme.
    "Workspace.fadesInactivePanes" = false;
    "Workspace.showsActivePaneBorder" = true;
    "Workspace.activePaneBorderColor" = "cyan";
    # Stands in for the tmux status bar's PREFIX indicator.
    "Workspace.showsKeySequenceHints" = true;
    # Lets `rex open` in any session, remote ones included, open URLs here (lazygit's O for a PR).
    "rex.client.remoteControl" = true;
  };
  # The theme list is binary data, which targets.darwin.defaults can't write.
  home.activation.rexTheme = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run /usr/bin/defaults write com.superlogical.rex Workspace.customThemes -data "$(/usr/bin/xxd -p ${customThemes} | /usr/bin/tr -d '\n')"
    ''
  );
}
