# Rex (superlogical.com/rex): the rex CLI, terminfo, ssh guard, and a tmux-style keymap.
# The Mac app reads this init.lua for its keys; iOS runs keys on the server that owns the session, so servers get it too.
# Servers also run system/rex.nix.
{ inputs, ... }:
{
  imports = [ inputs.rex.homeManagerModules.default ];

  programs.rex = {
    enable = true;
    # Rex has no default prefix; these mirror home/shell/tmux.nix (C-a, | and - splits).
    config = ''
      rex.bind("ctrl+a>c", "client.tab.new")
      rex.bind("ctrl+a>n", "client.tab.next")
      rex.bind("ctrl+a>p", "client.tab.previous")
      rex.bind("ctrl+a>shift+\\", "pane.split", { direction = "right" })
      rex.bind("ctrl+a>-", "pane.split", { direction = "down" })
      rex.bind("ctrl+a>z", "pane.zoom")
      rex.bind("ctrl+a>x", "pane.close")
      rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })
    '';
  };
}
