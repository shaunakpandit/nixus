# macOS on AeroSpace. Pair with system/profiles/mac.nix.
{ lib, ... }:
{
  imports = [
    ./base.nix
    ../aerospace.nix
    ../choose.nix
    ../ghostty.nix
    ../followTerminal.nix
    ../zen.nix
    ../shell/claudeCode.nix
  ];

  # Stylix themes these even when the app isn't installed; on macOS they'd only clutter $HOME.
  stylix.targets =
    lib.genAttrs
      [
        "blender"
        "forge"
        "gedit"
        "gtk"
        "gtksourceview"
        "sxiv"
        "vencord"
        "xresources"
      ]
      (_: {
        enable = false;
      });
}
