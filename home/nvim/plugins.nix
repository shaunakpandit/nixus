# Plugins, each lazy-loaded by lz.n on its own trigger (https://github.com/nvim-neorocks/lz.n).
# The attribute name must be the package's pname. A plugin with `lazy = true` and no trigger loads
# the first time something `require`s it (lzn-auto-require).
# Triggers: "User LazyFile" fires when the first file is read, before LSP clients start; DeferredUIEnter
# fires after the first screen is drawn.
{ lib, pkgs, ... }:
let
  inherit (lib.generators) mkLuaInline;
  lazyFile = {
    event = "User";
    pattern = "LazyFile";
  };
  key = mode: lhs: action: {
    inherit mode action;
    key = lhs;
  };
  luaKey =
    mode: lhs: action: desc:
    key mode lhs action
    // {
      inherit desc;
      lua = true;
    };
in
{
  programs.nvf.settings.vim = {
    globals = {
      fff = {
        lazy_sync = true;
        debug = {
          enabled = true;
          show_scores = true;
        };
      };
      db_ui_save_location = "~/dev/queries";
      tmux_navigator_no_mappings = 1;
    };

    lazy.plugins = with pkgs.vimPlugins; {
      "gitsigns.nvim" = {
        package = gitsigns-nvim;
        setupModule = "gitsigns";
        setupOpts.signcolumn = true;
        event = [ lazyFile ];
      };

      nvim-web-devicons = {
        package = nvim-web-devicons;
        lazy = true;
      };

      nvim-autopairs = {
        package = nvim-autopairs;
        setupModule = "nvim-autopairs";
        event = [ "InsertEnter" ];
      };

      "render-markdown.nvim" = {
        package = render-markdown-nvim;
        setupModule = "render-markdown";
        setupOpts.heading.backgrounds = [ ];
        ft = [ "markdown" ];
      };

      # Loads with the first file too: its plugin/ file adds completion capabilities to every LSP
      # config, which must happen before a client starts.
      "blink.cmp" = {
        package = blink-cmp;
        setupModule = "blink.cmp";
        event = [
          lazyFile
          "InsertEnter"
          "CmdlineEnter"
        ];
        setupOpts = {
          fuzzy.implementation = "prefer_rust_with_warning";
          signature.enabled = true;
          keymap = {
            preset = "default";
            "<C-space>" = [ ];
            "<C-p>" = [ ];
            "<Tab>" = [ ];
            "<S-Tab>" = [ ];
            "<C-y>" = [
              "show"
              "show_documentation"
              "hide_documentation"
            ];
            "<C-n>" = [ "select_and_accept" ];
            "<C-k>" = [
              "select_prev"
              "fallback"
            ];
            "<C-j>" = [
              "select_next"
              "fallback"
            ];
            "<C-b>" = [
              "scroll_documentation_down"
              "fallback"
            ];
            "<C-f>" = [
              "scroll_documentation_up"
              "fallback"
            ];
            "<C-l>" = [
              "snippet_forward"
              "fallback"
            ];
            "<C-h>" = [
              "snippet_backward"
              "fallback"
            ];
            "<C-e>" = [ "hide" ];
          };
          appearance = {
            use_nvim_cmp_as_default = true;
            nerd_font_variant = "normal";
          };
          completion = {
            documentation = {
              auto_show = true;
              auto_show_delay_ms = 200;
              window = {
                border = "rounded";
                winhighlight = "Normal:Normal,FloatBorder:FloatBorder,CursorLine:BlinkCmpDocCursorLine,Search:None";
              };
            };
            menu = {
              border = "rounded";
              draw.gap = 2;
              winhighlight = "Normal:Normal,FloatBorder:FloatBorder,CursorLine:BlinkCmpMenuSelection,Search:None";
            };
          };
          cmdline.keymap = {
            preset = "inherit";
            "<CR>" = [
              "accept_and_enter"
              "fallback"
            ];
          };
          sources = {
            default = [
              "lsp"
              "dadbod"
            ];
            providers.dadbod.module = "vim_dadbod_completion.blink";
          };
        };
      };

      "fff.nvim" = {
        package = fff-nvim;
        setupModule = "fff";
        setupOpts = {
          layout.prompt_position = "top";
          keymaps = {
            move_up = [
              "<Up>"
              "<C-k>"
            ];
            move_down = [
              "<Down>"
              "<C-j>"
            ];
          };
        };
        keys = [
          (luaKey "n" "ff" "function() require('fff').find_files() end" "FFFind files")
          (luaKey "n" "fw" "function() require('fff').live_grep() end" "FFLive grep")
          (luaKey "n" "fc" "function() require('fff').live_grep({ query = vim.fn.expand('<cword>') }) end"
            "FFLive grep word under cursor"
          )
          (luaKey "n" "fg" "function() require('fff').find_files({ query = 'git:modified ' }) end"
            "FFLive find files in git diff"
          )
          (luaKey "n" "fG" "function() require('fff').live_grep({ query = 'git:modified ' }) end"
            "FFLive grep word in git diff"
          )
        ];
      };

      "flash.nvim" = {
        package = flash-nvim;
        setupModule = "flash";
        setupOpts.modes = {
          search.enabled = false;
          char = {
            enabled = true;
            jump_labels = true;
            keys = [ ];
          };
        };
        keys = [
          (luaKey [ "n" "x" "o" ] "s" "function() require('flash').jump() end" "Flash")
          (luaKey [ "n" "x" "o" ] "S" "function() require('flash').treesitter() end" "Flash Treesitter")
          (luaKey "o" "r" "function() require('flash').remote() end" "Remote Flash")
          (luaKey [ "o" "x" ] "R" "function() require('flash').treesitter_search() end" "Treesitter Search")
          (luaKey "c" "<C-s>" "function() require('flash').toggle() end" "Toggle Flash Search")
        ];
      };

      # always_show_bufferline = false: the line appears once a second buffer opens, after startup.
      "bufferline.nvim" = {
        package = bufferline-nvim;
        setupModule = "bufferline";
        setupOpts.options = {
          style_preset = mkLuaInline "require('bufferline').style_preset.minimal";
          diagnostics = "nvim_lsp";
          always_show_bufferline = false;
        };
        event = [ "DeferredUIEnter" ];
      };

      # Loads right after startup rather than on its keys, so the ring sees every yank.
      "yanky.nvim" = {
        package = yanky-nvim;
        setupModule = "yanky";
        setupOpts = {
          ring = {
            history_length = 100;
            storage = "shada";
            sync_with_numbered_registers = true;
            cancel_event = "update";
            ignore_registers = [ "_" ];
            update_register_on_cycle = false;
          };
          system_clipboard.sync_with_ring = true;
        };
        event = [ "DeferredUIEnter" ];
        keys = [
          (key [ "n" "x" ] "p" "<Plug>(YankyPutAfter)")
          (key [ "n" "x" ] "P" "<Plug>(YankyPutBefore)")
          (key [ "n" "x" ] "gp" "<Plug>(YankyGPutAfter)")
          (key [ "n" "x" ] "gP" "<Plug>(YankyGPutBefore)")
          (key "n" "<c-p>" "<Plug>(YankyPreviousEntry)")
          (key "n" "<c-n>" "<Plug>(YankyNextEntry)")
        ];
      };

      # Loaded by the format-on-save autocmd's require("conform").
      "conform.nvim" = {
        package = conform-nvim;
        setupModule = "conform";
        cmd = [ "ConformInfo" ];
        setupOpts.formatters_by_ft = {
          lua = [ "stylua" ];
          go = [
            "goimports"
            "gofmt"
          ];
          typescript = [ "dprint" ];
          typescriptreact = [ "dprint" ];
          php = [ ];
          nix = [
            "nixfmt"
            "nixpkgs-fmt"
          ];
          python = [ "ruff_format" ];
        };
      };

      # vim-dadbod itself lands in start/ as a nixpkgs dependency of these two; it's autoloaded Vimscript.
      vim-dadbod-ui = {
        package = vim-dadbod-ui;
        cmd = [
          "DBUI"
          "DBUIToggle"
          "DBUIAddConnection"
          "DBUIFindBuffer"
        ];
        keys = [ (key "n" "<leader>db" "<cmd>DBUIToggle<cr>" // { desc = "DB connect"; }) ];
        before = ''
          -- Connection URLs come from the environment at runtime, never from this repo.
          local dbs = {}
          local function add(name, variable)
            table.insert(dbs, { name = name, url = function() return vim.env[variable] end })
          end
          if vim.env.LOCAL_LOGGING_DB_URL and vim.env.LOCAL_LOGGING_DB_URL ~= "" then
            add("localLogging", "LOCAL_LOGGING_DB_URL")
            add("localTestlit", "LOCAL_TESTLIT_DB_URL")
            add("alphaLogging", "ALPHA_LOGGING_DB_URL")
            add("alphaTestlit", "ALPHA_TESTLIT_DB_URL")
          end
          if vim.env.MUSIC_LEAGUE_DB_URL and vim.env.MUSIC_LEAGUE_DB_URL ~= "" then
            add("musicleague", "MUSIC_LEAGUE_DB_URL")
          end
          vim.g.dbs = dbs
        '';
      };
      # blink's dadbod source requires it.
      vim-dadbod-completion = {
        package = vim-dadbod-completion;
        lazy = true;
      };

      vim-tmux-navigator =
        let
          # Outside tmux but inside Rex, moving past nvim's last window moves to the next Rex pane;
          # Rex sends these keys to nvim while it's in front (home/rex.nix).
          navigate =
            lhs: wincmd: tmuxCommand: direction:
            luaKey "n" lhs ''
              function()
                if vim.env.TMUX then return vim.cmd("${tmuxCommand}") end
                local window = vim.api.nvim_get_current_win()
                vim.cmd.wincmd("${wincmd}")
                if vim.env.REX_BLOCK and window == vim.api.nvim_get_current_win() then
                  vim.system({ "rex", "focus", "${direction}", "--wrap" })
                end
              end
            '' "Move to the window or pane ${direction}";
        in
        {
          package = vim-tmux-navigator;
          keys = [
            (navigate "<C-h>" "h" "TmuxNavigateLeft" "left")
            (navigate "<C-j>" "j" "TmuxNavigateDown" "down")
            (navigate "<C-k>" "k" "TmuxNavigateUp" "up")
            (navigate "<C-l>" "l" "TmuxNavigateRight" "right")
            (key "n" "<C-\\>" "<cmd>TmuxNavigatePrevious<cr>")
          ];
        };
    };
  };
}
