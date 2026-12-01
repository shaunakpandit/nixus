{ lib, ... }:
let
  inherit (lib.generators) mkLuaInline;
in
{
  programs.nvf.settings.vim = {
    autocmds = [
      {
        event = [ "TextYankPost" ];
        desc = "Highlight when yanking (copying) text";
        callback = mkLuaInline "function() vim.hl.on_yank() end";
      }
      {
        event = [ "BufWritePre" ];
        desc = "Format buffer on save";
        callback = mkLuaInline ''
          function(args)
            require("conform").format({ bufnr = args.buf })
          end
        '';
      }
      {
        event = [ "VimResized" ];
        desc = "Resize splits when the window is resized";
        callback = mkLuaInline ''
          function()
            local current_tab = vim.fn.tabpagenr()
            vim.cmd("tabdo wincmd =")
            vim.cmd("tabnext " .. current_tab)
          end
        '';
      }
      {
        event = [ "BufReadPost" ];
        desc = "Go to the last location when opening a buffer";
        callback = mkLuaInline ''
          function(event)
            local buf = event.buf
            if vim.bo[buf].filetype == "gitcommit" or vim.b[buf].lazyvim_last_loc then
              return
            end
            vim.b[buf].lazyvim_last_loc = true
            local mark = vim.api.nvim_buf_get_mark(buf, '"')
            if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(buf) then
              pcall(vim.api.nvim_win_set_cursor, 0, mark)
            end
          end
        '';
      }
      {
        event = [ "FileType" ];
        pattern = [
          "PlenaryTestPopup"
          "checkhealth"
          "dbout"
          "gitsigns-blame"
          "grug-far"
          "help"
          "lspinfo"
          "neotest-output"
          "neotest-output-panel"
          "neotest-summary"
          "notify"
          "qf"
          "snacks_win"
          "spectre_panel"
          "startuptime"
          "tsplayground"
        ];
        desc = "Close some filetypes with q";
        callback = mkLuaInline ''
          function(event)
            vim.bo[event.buf].buflisted = false
            vim.schedule(function()
              vim.keymap.set("n", "q", function()
                vim.cmd("close")
                pcall(vim.api.nvim_buf_delete, event.buf, { force = true })
              end, { buffer = event.buf, silent = true, desc = "Quit buffer" })
            end)
          end
        '';
      }
      {
        event = [ "FileType" ];
        pattern = [ "man" ];
        desc = "Unlist man buffers so they close easily";
        callback = mkLuaInline "function(event) vim.bo[event.buf].buflisted = false end";
      }
      {
        event = [ "FileType" ];
        pattern = [
          "text"
          "plaintex"
          "typst"
          "gitcommit"
          "markdown"
        ];
        desc = "Wrap and spell-check text filetypes";
        callback = mkLuaInline ''
          function()
            vim.opt_local.wrap = true
            vim.opt_local.spell = true
          end
        '';
      }
      {
        event = [ "FileType" ];
        pattern = [
          "json"
          "jsonc"
          "json5"
        ];
        desc = "Show json quotes";
        callback = mkLuaInline "function() vim.opt_local.conceallevel = 0 end";
      }
      {
        event = [ "BufWritePre" ];
        desc = "Create missing parent directories on save";
        callback = mkLuaInline ''
          function(event)
            if event.match:match("^%w%w+:[\\/][\\/]") then
              return
            end
            local file = vim.uv.fs_realpath(event.match) or event.match
            vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
          end
        '';
      }
      {
        event = [ "FileType" ];
        pattern = [ "netrw" ];
        desc = "Netrw keymaps";
        callback = mkLuaInline ''
          function()
            local bs = { buffer = true, silent = true }
            local bsr = { buffer = true, remap = true, silent = true }
            vim.keymap.set("n", "<C-c>", "<cmd>bd<CR>", bs)
            vim.keymap.set("n", "<Tab>", "mf", bsr)
            vim.keymap.set("n", "<S-Tab>", "mF", bsr)
            vim.keymap.set("n", "n", function()
              local dir = vim.b.netrw_curdir or vim.fn.expand("%:p:h")
              vim.ui.input({ prompt = "Enter filename: " }, function(input)
                if input and input ~= "" then
                  vim.cmd("!touch " .. vim.fn.shellescape(dir .. "/" .. input))
                  vim.api.nvim_feedkeys("<C-l>", "n", false)
                end
              end)
            end, bs)
          end
        '';
      }
      {
        event = [ "LspAttach" ];
        desc = "Highlight references of the word under the cursor";
        callback = mkLuaInline ''
          function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            if not client or not client:supports_method("textDocument/documentHighlight") then
              return
            end
            local group = vim.api.nvim_create_augroup("lsp_document_highlight_" .. args.buf, { clear = true })
            vim.api.nvim_create_autocmd("CursorHold", {
              group = group,
              buffer = args.buf,
              callback = function() vim.lsp.buf.document_highlight() end,
            })
            vim.api.nvim_create_autocmd("CursorMoved", {
              group = group,
              buffer = args.buf,
              callback = function() vim.lsp.buf.clear_references() end,
            })
            vim.api.nvim_create_autocmd("LspDetach", {
              group = group,
              buffer = args.buf,
              callback = function()
                vim.lsp.buf.clear_references()
                vim.api.nvim_clear_autocmds({ group = group, buffer = args.buf })
              end,
            })
          end
        '';
      }
    ];

    luaConfigRC.misc = ''
      -- Built-in opt package: clears search highlighting after 'updatetime' and on insert.
      vim.cmd("packadd! nohlsearch")

      vim.api.nvim_create_user_command("GitBlameLine", function()
        local line_number = vim.fn.line(".")
        local filename = vim.api.nvim_buf_get_name(0)
        print(vim.system({ "git", "blame", "-L", line_number .. ",+1", filename }):wait().stdout)
      end, { desc = "Print the git blame for the current line" })

      -- Tells tmux (home/shell/tmux.nix, is_vim) that this pane runs nvim. SUFACE_NVIM_IN_SHELL
      if vim.env.TMUX and vim.env.TMUX_PANE then
        local function mark_nvim(active)
          vim.fn.system({ "tmux", "set-option", "-p", "-t", vim.env.TMUX_PANE, "@nvim_active", active and "1" or "0" })
        end
        mark_nvim(true)
        vim.api.nvim_create_autocmd({ "VimLeavePre", "VimSuspend" }, { callback = function() mark_nvim(false) end })
        vim.api.nvim_create_autocmd("VimResume", { callback = function() mark_nvim(true) end })
      end
    '';
  };
}
