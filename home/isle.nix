# Isle (packages/isle.nix): bar, launcher, clipboard, audio mixer, timer, notifications and lock
# screen in one island at the top left, in place of mangobar and dunst. Panels open in the middle of
# the screen. Import it beside home/profiles/desktop.nix. fuzzel stays for the search prompts.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  isle = pkgs.callPackage ../packages/isle.nix { };
  colors = config.lib.stylix.colors.withHashtag;

  # Mango can't list its keys, so `isle keys` reads them from the settings. Both come from here.
  keys = {
    apps = "SUPER+SPACE";
    clipboard = "SUPER+SHIFT+c";
    panel = "SUPER+s";
    sound = "SUPER+a";
    projects = "SUPER+g";
    timer = "SUPER+u";
    load = "SUPER+w";
    system = "SUPER+y";
    dismiss = "SUPER+x";
    dnd = "SUPER+d";
    keys = "SUPER+SHIFT+slash";
  };
  bind =
    command: combination:
    let
      parts = lib.splitString "+" combination;
    in
    "${lib.concatStringsSep "+" (lib.init parts)},${lib.last parts},spawn,isle ${command}";

  settings = (pkgs.formats.toml { }).generate "isle.toml" {
    inherit keys;
    align = "left";
    readings = true;
    # Nix updates it.
    updates = false;
    font = config.stylix.fonts.monospace.name;
    icon_font = config.stylix.fonts.monospace.name;
    lock_picture = "${config.stylix.image}";
    terminal = "ghostty";
    editor = "nvim";
    project_dirs = [ "~/dev" ];
    open = {
      sound = lib.getExe pkgs.pavucontrol;
      time = "";
      load = "terminal btop";
    };
    # The buttons of mangobar (home/nightlight.nix, home/mangobar.nix, home/themeToggle.nix).
    commands = lib.mapAttrs (_: module: config.mangobar.settings.${module}.on-click) {
      "night light" = "custom/nightlight";
      caffeine = "custom/caffeine";
      "switch theme" = "custom/theme";
    };
    colors = {
      # A shade lighter than the windows, so the island stands out without a border.
      base = colors.base01;
      # The theme's highlight; base0D stays gray in limited palettes (home/dunst.nix).
      bright = colors.base0B;
      text = colors.base05;
      dim = colors.base04;
      faint = colors.base03;
      green = colors.base0B;
      aqua = colors.base0C;
      blue = colors.base0D;
      yellow = colors.base0A;
      plum = colors.base0E;
      clay = colors.base08;
      red = colors.base08;
    };
  };
in
{
  services.mangobar.enable = lib.mkForce false;
  services.dunst.enable = lib.mkForce false;

  home.packages = [ isle ];

  # Isle skips a line it can't read, so a typo would only show on screen.
  xdg.configFile."isle/config.toml".source = pkgs.runCommand "isle-config.toml" { } ''
    install -D ${settings} config/isle/config.toml
    XDG_CONFIG_HOME=$PWD/config ${lib.getExe isle} config check
    cp ${settings} $out
  '';

  wayland.windowManager.mango.settings = {
    bindn = lib.mapAttrsToList bind keys;
    # It animates itself.
    layer_rule = [ "no_animation:1,no_blur:1,no_shadow:1,layer_name:isle" ];
  };

  # Needs no restart for new settings: it rereads them when the file changes.
  systemd.user.services.isle = {
    Unit = {
      Description = "Isle";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
    };
    Service = {
      ExecStart = lib.getExe isle;
      Restart = "on-failure";
      # Apps opened from the launcher live in this unit and must outlive it. The island itself ends
      # with the process that is killed.
      KillMode = "process";
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
}
