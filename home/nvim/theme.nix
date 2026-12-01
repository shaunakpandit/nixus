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
in
lib.mkIf (nvim ? plugin) {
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
            else
              "require(${builtins.toJSON nvim.module}).load()"
          }
        '';
      };
    };
}
