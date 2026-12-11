-- The configuration that the README describes, without a plugin manager. The
-- recorder copies it to ~/.config/nvim/init.lua in the session.
require("hangar").setup()
vim.lsp.config("lua_ls", {
  cmd = { "lua-language-server" },
  filetypes = { "lua" },
  -- The server publishes no diagnostic for a file without a workspace root.
  root_markers = { ".luarc.json" },
})
vim.lsp.enable("lua_ls")
require("conform").setup({ formatters_by_ft = { lua = { "stylua" } } })
vim.diagnostic.config({ virtual_text = true })
