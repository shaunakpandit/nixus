# Bar button that swaps live between the host's theme and its dark/light partner in themes/pairs.nix.
# The partner is a home-manager specialisation, prebuilt next to the base generation; the button
# activates one or the other as the user, so `rb` or a reboot returns to var.theme.
{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  pairs = import ../themes/pairs.nix;
  partners = pairs // lib.mapAttrs' (dark: light: lib.nameValuePair light dark) pairs;
  themes = osConfig.lib.themes;
  partner = themes.${partners.${config.var.theme}};
  state = "\${XDG_STATE_HOME:-$HOME/.local/state}";
  hm = osConfig.home-manager;

  run = pkgs.writeShellApplication {
    name = "theme-toggle-run";
    runtimeInputs = [
      pkgs.systemd
      osConfig.nix.package
      osConfig.programs.mango.package
    ];
    text = ''
      generation=$(readlink -f "${state}/home-manager/gcroots/current-home")
      base="${state}/theme-toggle/base"
      if [ -e "$generation/specialisation/theme-toggle" ]; then
        mkdir -p "$(dirname "$base")"
        # A GC root, so the base generation survives while the partner is active.
        nix-store --add-root "$base" --realise "$generation" > /dev/null
        target="$generation/specialisation/theme-toggle"
      else
        target=$(readlink -f "$base")
      fi
      # As home-manager's NixOS service runs it (home-manager/nixos/default.nix).
      ${
        lib.optionalString (
          hm.backupFileExtension != null
        ) "HOME_MANAGER_BACKUP_EXT=${hm.backupFileExtension} "
      }"$target/activate" --driver-version ${if hm.enableLegacyProfileManagement then "0" else "1"}
      # Activation restarts the bar, dunst and the wallpaper, and Ghostty and tmux reload on their
      # files' onChange; mango only rereads its config when told.
      mmsg dispatch reload_config
    '';
  };

  # Activation restarts mangobar, which kills everything in its cgroup, the clicked toggle included,
  # so the toggle runs as its own unit; the fixed name also refuses a second click mid-activation.
  toggle = pkgs.writeShellScriptBin "theme-toggle" ''
    exec ${lib.getExe' pkgs.systemd "systemd-run"} --user --collect --quiet --unit=theme-toggle ${lib.getExe run}
  '';
in
{
  assertions = [
    {
      assertion =
        lib.sort lib.lessThan (lib.attrNames pairs ++ lib.attrValues pairs)
        == lib.sort lib.lessThan osConfig.var.themes
        && lib.all (
          dark: themes.${dark}.polarity == "dark" && themes.${pairs.${dark}}.polarity == "light"
        ) (lib.attrNames pairs);
      message = "themes/pairs.nix must map every dark theme to one light theme, each theme exactly once.";
    }
  ];

  specialisation.theme-toggle.configuration = {
    lib.theme = lib.mkForce partner;
    stylix = {
      base16Scheme = partner.scheme;
      override = partner.colors;
      inherit (partner) polarity;
      image = partner.wallpaper.main;
    };
  };

  mangobar.settings = {
    # After nightlight (default priority), before mangobar.nix's mkAfter block.
    modules-right = lib.mkOrder 1200 [ "custom/theme" ];
    "custom/theme" = {
      exec = "echo ${if config.lib.theme.polarity == "dark" then "🌃" else "🏙️"}";
      interval = "once";
      on-click = lib.getExe toggle;
    };
  };
}
