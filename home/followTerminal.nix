# Terminal programs take their colors from the terminal they run in, so they match whichever of var.theme
# and its dark/light partner (themes/pairs.nix) it shows. Rex switches between the two (home/rex.nix).
# Programs with a theme per background get both; the rest use the terminal's own 16 colors. Importing this
# defines lib.partner, which home/nvim/theme.nix, shell/tuicr.nix and shell/claudeCodeHost.nix check for.
{
  config,
  osConfig,
  lib,
  extendModules,
  ...
}:
let
  inherit (config.lib) partner;
  # `own` for the background var.theme is made for, `other` for its partner's.
  byBackground = own: other: {
    ${config.stylix.polarity} = own;
    ${partner.stylix.polarity} = other;
  };
  tuicrThemes = byBackground "stylix" "stylix-partner";
  batThemes = byBackground "base16-stylix" "base16-stylix-partner";
in
{
  # This home-manager config restyled with the partner theme.
  lib.partner =
    (extendModules {
      modules = [
        # Else the partner would evaluate its own partner, without end.
        { disabledModules = [ ./followTerminal.nix ]; }
        (import ../themes/partner.nix {
          inherit lib;
          inherit (osConfig.lib) themes;
          inherit (config.var) theme;
        })
      ];
    }).config;

  programs.tuicr = {
    themes.stylix-partner = partner.programs.tuicr.themes.stylix;
    settings = {
      theme_dark = tuicrThemes.dark;
      theme_light = tuicrThemes.light;
    };
  };

  programs.bat = {
    themes.base16-stylix-partner = { inherit (partner.programs.bat.themes.base16-stylix) src file; };
    config = {
      theme = lib.mkForce "auto";
      theme-dark = batThemes.dark;
      theme-light = batThemes.light;
    };
  };

  stylix.targets = lib.genAttrs [ "fzf" "lazygit" "starship" "yazi" ] (_: {
    enable = false;
  });
  programs.fzf.defaultOptions = [ "--color=base16" ];

  # Claude Code's diff tints (shell/claudeCodeHost.nix), which Rex's themes also define.
  programs.ghostty.settings.palette = lib.mapAttrsToList (
    slot: tint: "${slot}=${tint}"
  ) config.lib.claudeTints;
}
