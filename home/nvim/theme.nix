# The colorscheme: stylix's base16 one (its nvf target), unless the theme's optional `nvim` block
# (system/stylix.nix) names a colorscheme plugin, which then loads with the theme's options instead.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.lib.theme) nvim;
  # The colorscheme code: ours below, or the base16 one nvf's theme module writes for stylix.
  luaConfigRC = config.programs.nvf.settings.vim.luaConfigRC;
  colorscheme = (luaConfigRC.colorscheme or luaConfigRC.theme).data;
in
lib.mkMerge [
  (lib.mkIf (nvim ? plugin) {
    stylix.targets.nvf.enable = false;

    # A function so `lib` is nvf's, which carries lib.nvim. Before pluginConfigs, so plugins that
    # derive their colors from it (bufferline) see the colorscheme.
    programs.nvf.settings =
      { lib, ... }:
      {
        vim = {
          startPlugins = [ pkgs.vimPlugins.${nvim.plugin} ];
          luaConfigRC.colorscheme = lib.nvim.dag.entryBefore [ "pluginConfigs" ] ''
            require(${builtins.toJSON nvim.module}).setup(${lib.nvim.lua.toLuaObject (nvim.options or { })})
            ${
              if nvim ? colorscheme then
                "vim.cmd.colorscheme(${builtins.toJSON nvim.colorscheme})"
              # The variant explicitly: black-metal otherwise follows 'background', which Neovim
              # sets from the terminal's color and so can disagree with the theme mid-switch.
              else
                "require(${builtins.toJSON nvim.module}).load(nil, ${builtins.toJSON config.lib.theme.polarity})"
            }
          '';
        };
      };
  })
  {
    # Neovim's config is baked into the package on PATH, which the theme toggle doesn't change, so a
    # new instance then runs the active generation's colorscheme file after the baked one.
    programs.nvf.settings =
      { lib, ... }:
      {
        vim.luaConfigRC.activeColorscheme =
          lib.nvim.dag.entryBetween [ "pluginConfigs" "lazyConfigs" ] [ "colorscheme" "theme" ]
            ''
              if vim.uv.fs_stat(${builtins.toJSON "${config.xdg.configHome}/nvim/colorscheme.lua"}) then
                dofile(${builtins.toJSON "${config.xdg.configHome}/nvim/colorscheme.lua"})
              end
            '';
      };

    # Running instances replay the colorscheme code over their RPC sockets when it changes, so `rb`
    # and the theme toggle (home/themeToggle.nix) apply without restarting Neovim. Dark and light
    # partners use the same colorscheme plugin, so it is already loaded. Neovim names its socket
    # after the program name, which nvf's wrapper sets to nvf. An instance that can't answer (stopped
    # with ctrl-z) would block the call forever, and with it home-manager's activation, hence timeout.
    xdg.configFile."nvim/colorscheme.lua" = {
      text = colorscheme;
      onChange = ''
        for socket in "''${XDG_RUNTIME_DIR:-/run/user/$UID}"/{nvim,nvf}.*.0; do
          if [[ -S $socket ]]; then
            ${lib.getExe' pkgs.coreutils "timeout"} 2 ${lib.getExe pkgs.neovim-unwrapped} --server "$socket" \
              --remote-expr "execute('luafile ${config.xdg.configHome}/nvim/colorscheme.lua')" > /dev/null 2>&1 || true
          fi
        done
      '';
    };
  }
]
