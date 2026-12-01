# Hand-rolled statusline: [dir/file] [branch +a ~c -r] ... [lsp clients] filetype [pos line:col].
# <leader>sp and <leader>sb toggle the path and branch.
{
  # A function so `lib` is nvf's, which carries lib.nvim. After pluginConfigs so the colorscheme
  # doesn't clear StatusLineDim.
  programs.nvf.settings =
    { lib, ... }:
    {
      vim.luaConfigRC.statusline = lib.nvim.dag.entryAfter [ "pluginConfigs" ] ''
        local state = { show_path = true, show_branch = true }
        local placeholder_hl = "StatusLineDim"
        -- Nerd Font glyphs U+F115 (folder) and U+F070 (eye-slash), as UTF-8 bytes.
        local path_hidden, branch_hidden = "\239\132\149", "\239\129\176"
        vim.api.nvim_set_hl(0, placeholder_hl, { link = "Comment" })

        local function hl(group, text)
          return string.format("%%#%s#%s%%*", group, text)
        end

        local function filepath()
          local path = vim.fn.fnamemodify(vim.fn.expand("%"), ":~:.:h")
          if path == "" or path == "." then
            return ""
          end
          if state.show_path then
            return string.format("%%<%s/", path)
          end
          return hl(placeholder_hl, path_hidden .. "/")
        end

        local function git()
          local info = vim.b.gitsigns_status_dict
          if not info or info.head == "" then
            return ""
          end
          local function count(sign, number)
            return (number and number ~= 0) and (" " .. sign .. number) or ""
          end
          local head = state.show_branch and info.head or hl(placeholder_hl, branch_hidden)
          return "[ " .. head .. count("+", info.added) .. count("~", info.changed) .. count("-", info.removed) .. "]"
        end

        local function lsp()
          local names = vim.tbl_map(function(client) return client.name end, vim.lsp.get_clients({ bufnr = 0 }))
          return #names == 0 and "" or "[" .. table.concat(names, ", ") .. "]"
        end

        Statusline = {
          active = function()
            return table.concat({ "[", filepath(), "%t] ", git(), "%=", lsp(), "%y [%P %l:%c]" })
          end,
          inactive = function()
            return " %t"
          end,
        }

        vim.keymap.set("n", "<leader>sp", function()
          state.show_path = not state.show_path
          vim.cmd("redrawstatus")
        end, { desc = "Toggle statusline path" })
        vim.keymap.set("n", "<leader>sb", function()
          state.show_branch = not state.show_branch
          vim.cmd("redrawstatus")
        end, { desc = "Toggle statusline git branch" })

        local group = vim.api.nvim_create_augroup("Statusline", { clear = true })
        vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, {
          group = group,
          callback = function() vim.opt_local.statusline = "%!v:lua.Statusline.active()" end,
        })
        vim.api.nvim_create_autocmd({ "WinLeave", "BufLeave" }, {
          group = group,
          callback = function() vim.opt_local.statusline = "%!v:lua.Statusline.inactive()" end,
        })
        vim.api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
          group = group,
          command = "redrawstatus",
        })
      '';
    };
}
