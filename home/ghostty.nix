{
  lib,
  config,
  pkgs,
  ...
}:
let
  inherit (config.lib) theme;
in
{
  programs.ghostty = {
    enable = true;
    # nixpkgs builds Ghostty from source only on Linux; ghostty-bin is the signed macOS release.
    package = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.ghostty-bin else pkgs.ghostty;
    systemd.enable = pkgs.stdenv.hostPlatform.isLinux;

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

  # Open windows reread their config on SIGUSR2, so `rb` and the theme toggle apply without a restart.
  # nixpkgs wraps the Linux binary, so the process is named .ghostty-wrapped, cut to 15 characters.
  xdg.configFile = lib.genAttrs [ "ghostty/config" "ghostty/themes/stylix" ] (_: {
    onChange = "${lib.getExe' pkgs.procps "pkill"} -USR2 -x 'ghostty|\\.ghostty-wrappe' || true";
  });

  stylix.targets.ghostty = {
    enable = true;
    fonts.enable = true;
    colors = {
      enable = true;
    };
  };
}
