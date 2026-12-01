{ config, pkgs, ... }:
{
  xdg.configFile."nvim" = {
    source = builtins.filterSource (
      path: _type: baseNameOf path != "nvim-pack-lock.json"
    ) ../../dots/nvim;
    recursive = true;
  };
  # Required by lua/plugins/init.lua.
  xdg.configFile."nvim/lua/theme.lua".text = config.lib.theme.nvim;

  xdg.desktopEntries.nvim = {
    name = "Neovim";
    comment = "Edit text files";
    exec = "ghostty -e nvim %F";
    icon = "nvim";
    terminal = false;
    categories = [
      "Utility"
      "TextEditor"
    ];
    mimeType = [
      "text/plain"
      "text/x-python"
      "text/x-tex"
    ];
  };

  home.packages = with pkgs; [
    nodejs
    nil
  ];

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    withNodeJs = true;
    withPython3 = true;
    withRuby = true;

    plugins = with pkgs.vimPlugins; [
      # for c-j c-k recognition within devenv
      vim-tmux-navigator
    ];

    extraPackages = with pkgs; [
      # TypeScript / JavaScript / PHP
      vtsls
      dprint
      intelephense
      phpstan
      vscode-langservers-extracted # Provides css-languageserver

      # Go
      gopls
      gofumpt
      gotools # Provides goimports
      golines
      gomodifytags
      gotests

      # Lua
      lua-language-server
      stylua

      # nvim-treesitter compiles its parsers with these
      tree-sitter
      gcc

      # General
      bash-language-server
      rust-analyzer
      helm-ls
      superhtml

      # Nix
      nil
      nixfmt-rs
      nixpkgs-fmt

      # python
      basedpyright
      ruff

      # markdown
      markdown-oxide
    ];
  };

  stylix.targets.neovim = {
    enable = true;
    colors.enable = true;
  };
}
