# Global keymaps. A plugin's own keymaps live in its lz.n `keys` in plugins.nix, so pressing one loads it.
let
  bind =
    mode: key: action: options:
    {
      inherit mode key action;
    }
    // options;
  # A normal-mode map whose action is a Lua function.
  lua =
    key: action: options:
    bind "n" key action (options // { lua = true; });
in
{
  programs.nvf.settings.vim.keymaps = [
    (bind [ "n" "v" "x" ] "<leader>O" "<Cmd>restart<CR>" { desc = "Restart vim."; })
    (bind "n" "<Esc>" ":noh<CR><Esc>" { desc = "clear highlights"; })

    # movement
    (bind "n" "gh" "0" { desc = "Jump: Start of line"; })
    (bind "n" "gl" "$" { desc = "Jump: End of line"; })
    (bind [ "n" "v" "x" ] "<leader>n" ":norm " {
      desc = "ENTER NORM COMMAND.";
      silent = false;
    })
    # Open Netrw in the current file's directory
    (bind "n" "<Leader>ex" "<cmd>ex %:p:h<CR>" { })
    (bind "i" "jk" "<Esc>" { desc = "Exit mode"; })

    # buffers
    (bind "n" "<leader>qq" ":q<CR>" { desc = "Exit buffer"; })
    (bind "n" "QQ" ":qa!<enter>" { desc = "Exit buffer"; })
    (bind "n" "<leader>ww" ":noau w<CR>" { desc = "Save buffer without autocommand"; })
    (bind "n" "WW" ":w!<enter>" { desc = "Save buffer"; })
    (bind "n" "<S-h>" ":bprevious<CR>" { })
    (bind "n" "<S-l>" ":bnext<CR>" { })
    (bind "n" "<leader>bd" "<cmd>bd<CR>" { })
    (bind "n" "<leader>bD" "<cmd>bd!<CR>" { })
    (bind "n" "<leader>bo" "<cmd>BufferLineCloseOthers<CR>" { })
    (bind "n" "<leader>bl" "<cmd>BufferLineCloseRight<CR>" { })
    (bind "n" "<leader>bh" "<cmd>BufferLineCloseLeft<CR>" { })

    # windows; normal-mode <C-h/j/k/l> belong to vim-tmux-navigator
    (bind "t" "<Esc>" "<C-\\><C-n>" { })
    (bind [ "t" "i" ] "<C-h>" "<C-\\><C-n><C-w>h" {
      desc = "Go to Left Window";
      noremap = false;
    })
    (bind [ "t" "i" ] "<C-j>" "<C-\\><C-n><C-w>j" {
      desc = "Go to Lower Window";
      noremap = false;
    })
    (bind [ "t" "i" ] "<C-k>" "<C-\\><C-n><C-w>k" {
      desc = "Go to Upper Window";
      noremap = false;
    })
    (bind [ "t" "i" ] "<C-l>" "<C-\\><C-n><C-w>l" {
      desc = "Go to Right Window";
      noremap = false;
    })
    (bind "n" "<C-Up>" "<cmd>resize +2<cr>" { desc = "Increase Window Height"; })
    (bind "n" "<C-Down>" "<cmd>resize -2<cr>" { desc = "Decrease Window Height"; })
    (bind "n" "<C-Left>" "<cmd>vertical resize -2<cr>" { desc = "Decrease Window Width"; })
    (bind "n" "<C-Right>" "<cmd>vertical resize +2<cr>" { desc = "Increase Window Width"; })

    # LSP
    (bind "n" "fd" "<cmd>lua vim.lsp.buf.definition()<CR>" { desc = "Go to definition"; })
    (bind "n" "fr" "<cmd>lua vim.lsp.buf.references()<CR>" { desc = "Go to references"; })
    (bind "n" "fn" "<cmd>lua vim.lsp.buf.rename()<CR>" { desc = "Rename"; })
    (bind "n" "<Leader>fo" ":lua vim.lsp.buf.format()<CR>" { desc = "Format buffer with LSP"; })
    (bind "n" "<Leader>ca" ":lua vim.lsp.buf.code_action()<CR>" { desc = "Code action"; })

    # quickfix
    (lua "cz" ''
      function()
        vim.diagnostic.setqflist({ open = true, bufnr = 0 })
      end
    '' { desc = "Current buffer diagnostics -> quickfix"; })
    (bind "n" "cj" ":cn<CR>zz" { desc = "Next quickfix item"; })
    (bind "n" "ck" ":cp<CR>zz" { desc = "Previous quickfix item"; })

    (bind "n" "fh" "*N" { desc = "Highlight word under cursor"; })

    (lua "<leader>c" ''
      function()
        local line = vim.api.nvim_get_current_line()
        if line:match("%- %[ %]") then
          line = line:gsub("%- %[ %]", "- [x]", 1)
        elseif line:match("%- %[x%]") then
          line = line:gsub("%- %[x%]", "- [ ]", 1)
        end
        vim.api.nvim_set_current_line(line)
      end
    '' { desc = "Toggle markdown checkbox"; })

    (bind "x" "<leader>rp"
      ''
        function()
          local save_reg = vim.fn.getreg('"')
          local save_regtype = vim.fn.getregtype('"')
          vim.cmd('normal! "zy')
          local target = vim.fn.getreg("z")
          vim.fn.setreg('"', save_reg, save_regtype)
          if target == "" then
            return
          end
          local replacement = vim.fn.input("Replace with: ")
          if replacement == nil then
            return
          end
          local pattern = [[\V]] .. vim.fn.escape(target, [[\]])
          local repl = vim.fn.escape(replacement, [[\&/]])
          vim.cmd(string.format("%%s/%s/%s/gc", pattern, repl))
        end
      ''
      {
        desc = "Replace selected text in current file";
        lua = true;
      }
    )
  ];
}
