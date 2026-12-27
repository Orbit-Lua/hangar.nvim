-- A registry entry that installs StyLua with Mason. The recorder copies it to
-- ~/.config/nvim/init.lua in the session of install.tape. The release tag pins
-- the version of each package; record.lua holds the checksum of its registry.
require("mason").setup({
  registries = {
    "github:mason-org/mason-registry@2026-12-27-wavy-glove",
  },
})
require("hangar").setup({
  registry = {
    formatter = { stylua = { mason = "stylua", ft = { "lua" } } },
  },
})
require("conform").setup({ formatters_by_ft = { lua = { "stylua" } } })
