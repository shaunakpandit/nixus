# The colorscheme: stylix's base16 one (its nvf target), unless the theme's optional `nvim` block
# (system/stylix.nix) names a colorscheme plugin, which then loads with the theme's options instead.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.lib) theme;
  inherit (theme) nvim;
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
      let
        load =
          { nvim, polarity, ... }:
          ''
            require(${builtins.toJSON nvim.module}).setup(${lib.nvim.lua.toLuaObject (nvim.options or { })})
            ${
              if nvim ? colorscheme then
                "vim.cmd.colorscheme(${builtins.toJSON nvim.colorscheme})"
              # The variant explicitly: black-metal otherwise follows 'background', which Neovim
              # sets from the terminal's color and so can disagree with the theme mid-switch.
              else
                "require(${builtins.toJSON nvim.module}).load(nil, ${builtins.toJSON polarity})"
            }
          '';
        # Neovim sets 'background' from the terminal's color, at startup and whenever it changes.
        followTerminal = partner: ''
          local function follow_terminal()
            if vim.o.background == ${builtins.toJSON partner.polarity} then
              ${load partner}
            else
              ${load theme}
            end
            -- Else Neovim answers a change by loading the plugin's stock file of this name.
            vim.g.colors_name = nil
            -- The plugin sets 'background' from its script, which Neovim takes for the user's choice and
            -- stops following the terminal. Set from a callback, it counts as Neovim's own.
            vim.schedule(function() vim.o.background = vim.o.background end)
          end
          follow_terminal()
          vim.api.nvim_create_autocmd("OptionSet", {
            group = vim.api.nvim_create_augroup("follow_terminal", { clear = true }),
            pattern = "background",
            callback = function()
              if vim.v.option_old ~= vim.v.option_new then
                follow_terminal()
                -- For plugins that derive their colors from the colorscheme (bufferline).
                vim.api.nvim_exec_autocmds("ColorScheme", {})
              end
            end,
          })
        '';
      in
      {
        vim = {
          startPlugins = [ pkgs.vimPlugins.${nvim.plugin} ];
          luaConfigRC.colorscheme = lib.nvim.dag.entryBefore [ "pluginConfigs" ] (
            # home/followTerminal.nix
            if config.lib ? partner then followTerminal config.lib.partner.lib.theme else load theme
          );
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
    # after the program name, which nvf's wrapper sets to nvf.
    xdg.configFile."nvim/colorscheme.lua" = {
      text = colorscheme;
      onChange = ''
        for socket in "''${XDG_RUNTIME_DIR:-/run/user/$UID}"/{nvim,nvf}.*.0; do
          if [[ -S $socket ]]; then
            ${lib.getExe pkgs.neovim-unwrapped} --server "$socket" \
              --remote-expr "execute('luafile ${config.xdg.configHome}/nvim/colorscheme.lua')" > /dev/null 2>&1 || true
          fi
        done
      '';
    };
  }
]
