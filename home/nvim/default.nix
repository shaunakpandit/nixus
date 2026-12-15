# Neovim, configured in Nix through nvf (https://notashelf.github.io/nvf/options.html).
# Plugins lazy-load through lz.n (plugins.nix); stylix's nvf target sets the base16 colorscheme.
{
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    inputs.nvf.homeModules.default
    ./plugins.nix
    ./keymaps.nix
    ./autocmds.nix
    ./statusline.nix
    ./theme.nix
  ];

  programs.nvf = {
    enable = true;
    defaultEditor = true;
    settings.vim = {
      withNodeJs = true;
      withPython3 = true;
      withRuby = true;
      # vim.loader: caches compiled Lua modules, cutting require time at startup.
      enableLuaLoader = true;

      searchCase = "ignore";
      undoFile = {
        enable = true;
        path = lib.generators.mkLuaInline ''os.getenv("HOME") .. "/.vim/undodir"'';
      };
      options = {
        signcolumn = "yes:1";
        tabstop = 4;
        softtabstop = 4;
        shiftwidth = 4;
        shiftround = true;
        list = true;
        listchars = "tab:  ,multispace:  ,eol: ";
        numberwidth = 2;
        wrap = false;
        cursorline = true;
        scrolloff = 8;
        inccommand = "nosplit";
        completeopt = "menuone,preview,noinsert";
        winborder = "single";
        clipboard = "unnamedplus";
        updatetime = 100;
        foldlevel = 99;
        # nvf defaults that differ from stock Neovim, reset for parity with the old config.
        splitbelow = false;
        splitright = false;
        tm = 1000;
        writebackup = true;
      };
      globals.netrw_liststyle = 3;

      diagnostics.config.virtual_text = true;

      # nvim-lspconfig supplies each server's config (its lsp/<name>.lua); this only enables them.
      lsp.lspconfig.enable = true;
      lsp.servers =
        lib.genAttrs [
          "bashls"
          "gopls"
          "lua_ls"
          "texlab"
          "vtsls"
          "intelephense"
          "rust_analyzer"
          "helm_ls"
          "roslyn_ls"
          "cssls"
          "nil_ls"
          "superhtml"
          "basedpyright"
          "markdown_oxide"
        ] (_: { })
        // {
          # Without a project root it indexes the working directory; from ~ that walks into the Proton
          # Drive FUSE mount, where its reads hang unkillable and block hibernate.
          markdown_oxide.workspace_required = true;
        };

      treesitter = {
        enable = true;
        grammars = with pkgs.vimPlugins.nvim-treesitter.grammarPlugins; [
          go
          php
          phpdoc
          typescript
          tsx
          c_sharp
          css
          lua
          vim
          markdown
          markdown_inline
          html
          yaml
          nix
        ];
        indent.pattern = [
          "php"
          "go"
          "typescript"
          "typescriptreact"
          "cs"
          "lua"
          "markdown"
        ];
      };

      # On nvim's PATH only, not the user's.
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
  };

  # Opens text files in nvim from Linux file managers; macOS has no .desktop files.
  xdg.desktopEntries = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    nvim = {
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
  };

  home.packages = with pkgs; [
    nodejs
    nil
  ];
}
