{
  lib,
  config,
  ...
}:
let
  inherit (config.lib) theme;
in
{
  programs.ghostty = {
    enable = true;
    systemd.enable = true;

    settings = {
      font-thicken = true;

      mouse-hide-while-typing = true;
      macos-titlebar-style = "hidden";

      window-padding-x = 12;
      window-padding-y = 4;
      window-padding-balance = true;
      # ensures that app within ghostty owns background color
      window-padding-color = "extend";
      # window-step-resize = true;

      palette = lib.mapAttrsToList (
        index: slot: "${index}=${config.lib.stylix.colors.withHashtag.${slot}}"
      ) theme.ansi;
    }
    // theme.ghostty;
  };

  stylix.targets.ghostty = {
    enable = true;
    fonts.enable = true;
    colors = {
      enable = true;
    };
  };
}
