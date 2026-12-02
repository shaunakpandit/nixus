# Vimma (https://vimma.dev): Firefox with Vim modes and tmux keys. Privacy is LibreWolf's
# (its librewolf.cfg and policies, packages/vimma.nix) plus the same profile overrides,
# extensions and search engines as home/librewolf.nix, which the desktop profile imports.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  color = slot: config.lib.stylix.colors.withHashtag.${slot};
  librewolf = config.programs.librewolf.profiles.void;
in
{
  # home-manager builds its librewolf and floorp modules the same way.
  imports = [
    (import "${inputs.home-manager}/modules/programs/firefox/mkFirefoxModule.nix" {
      modulePath = [
        "programs"
        "vimma"
      ];
      name = "Vimma";
      wrappedPackageName = "vimma";
      platforms.linux.configPath = ".config/vimma/vimma";
      # Never used here, but the module reads it on every platform.
      platforms.darwin.configPath = "Library/Application Support/Vimma";
    })
  ];

  programs.vimma = {
    enable = true;
    package = import ../packages/vimma.nix pkgs;
    # LibreWolf already sets network.trr.mode 5; locked so DNS always goes to the LAN resolver.
    policies.DNSOverHTTPS = {
      Enabled = false;
      Locked = true;
    };
    profiles.void = {
      isDefault = true;
      settings = librewolf.settings // {
        # The agent window's CLI program. Vimma keeps it here, not in config.toml, and calls
        # the claude provider "not set up" until it is set.
        "vimma.agent.cli.claude-code.path" = lib.getExe' config.programs.claude-code.finalPackage "claude";
      };
      # Not the whole submodule: its read-only search file is LibreWolf's.
      search = {
        inherit (librewolf.search)
          force
          default
          privateDefault
          engines
          ;
      };
      # Vimium is left out: Vimma has its keys built in, and the two fight over them.
      extensions = {
        force = true;
        packages = with inputs.firefox-addons.packages.${pkgs.stdenv.hostPlatform.system}; [
          ublock-origin
          proton-pass
        ];
      };
    };
  };

  # A read-only store link is fine: Vimma then prints the lines it would have written.
  # Keys and options: https://github.com/vimma-browser/vimma/blob/v0.1.26/docs/guide.md#configtoml
  xdg.configFile."vimma/config.toml".source = (pkgs.formats.toml { }).generate "vimma-config.toml" {
    # As in home/shell/tmux.nix.
    keys = {
      prefix = "ctrl+a";
      split_vertical = [ "prefix+|" ];
      # prefix j is the window zap in tmux; it takes focus_pane_down's default, which keeps ctrl+j.
      goto_picker = [
        "prefix+j"
        "prefix+g"
        "ctrl+shift+a"
        "b"
      ];
      focus_pane_down = [ ];
      # tmux's session chooser; workspaces are Vimma's sessions.
      workspace_picker = [
        "prefix+s"
        "prefix+w"
      ];
      # As in Firefox, text fields included (Vimma's ctrl+w there deletes a word).
      close_tab = [
        "ctrl+w"
        "prefix+shift+x"
        "ctrl+f4"
        "x"
      ];
      # Firefox's history library had ctrl+shift+h.
      history_library = [ ];
      move_tab_left = [
        "ctrl+shift+h"
        "ctrl+shift+pageup"
      ];
      move_tab_right = [
        "ctrl+shift+l"
        "ctrl+shift+pagedown"
      ];
    };
    # Normal mode only, so text fields keep ctrl+h (delete) and ctrl+j/k (suggestions).
    modal.normal = {
      "<C-h>" = "focus_pane_left";
      "<C-j>" = "focus_pane_down";
      "<C-k>" = "focus_pane_up";
      "<C-l>" = "focus_pane_right";
      # As in Vimium.
      "J" = "previous_tab";
      "K" = "next_tab";
    };
    # Vim's ctrl+w pane keys, so ctrl+w closes at once instead of waiting for a second key. Panes
    # keep ctrl+h/j/k/l, prefix z, prefix shift+h/j/k/l and prefix r.
    unbind.normal = map (key: "<C-w>${key}") [
      "h"
      "j"
      "k"
      "l"
      "H"
      "J"
      "K"
      "L"
      "o"
      "<"
      ">"
      "+"
      "-"
    ];

    # Every palette key, since [theme.colors] fills in none. base16 has no bright or darker
    # shades, and the base24 slots skip the theme's overrides. The accent is tmux's.
    theme = {
      source = "file";
      font = config.stylix.fonts.monospace.name;
      colors =
        lib.mapAttrs (_: color) {
          accent = config.lib.theme.ansi."6" or "base0C";
          selection = "base02";
          muted = "base03";
          background = "base00";
          dark_background = "base00";
          darker_background = "base00";
          lighter_background = "base01";
          foreground = "base05";
          dark_foreground = "base04";
          light_foreground = "base06";
          bright_foreground = "base07";
          red = "base08";
          orange = "base09";
          yellow = "base0A";
          green = "base0B";
          cyan = "base0C";
          blue = "base0D";
          magenta = "base0E";
          brown = "base0F";
          bright_red = "base08";
          bright_yellow = "base0A";
          bright_green = "base0B";
          bright_cyan = "base0C";
          bright_blue = "base0D";
          bright_magenta = "base0E";
        }
        // {
          mode = config.lib.theme.polarity;
        };
    };

    # Proton Pass keeps the passwords; nix pins the version.
    passwords.save = false;
    updates.check = false;

    mcp.enabled = true;
    agent.default = "claude";
    agent.providers = [
      {
        name = "claude";
        kind = "cli";
        cli = "claude-code";
      }
    ];
  };

  programs.claude-code.mcpServers.vimma = {
    type = "stdio";
    command = lib.getExe' config.programs.vimma.finalPackage "vimma-ctl";
    args = [ "mcp" ];
  };
}
