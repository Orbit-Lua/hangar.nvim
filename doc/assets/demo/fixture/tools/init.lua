-- A linter and a Tree-sitter parser without a plugin manager. The recorder copies
-- it to ~/.config/nvim/init.lua in the session of tools.tape.
require("hangar").setup()
require("lint").linters_by_ft = { lua = { "luacheck" } }
vim.api.nvim_create_autocmd({ "BufWinEnter", "BufWritePost" }, {
  callback = function()
    require("lint").try_lint()
  end,
})
vim.diagnostic.config({ virtual_text = true })
