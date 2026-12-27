-- Gates nvim-lint from saved state. Each `linters_by_ft` table that the
-- consumer assigns becomes the linter activation and is filtered in place,
-- before nvim-lint runs and on each Hangar snapshot. `try_lint(names)` drops
-- the disabled linters that a caller names. nvim-lint keeps the diagnostics of
-- a linter until its next run, so Hangar clears them when it disables one.
local M = {}

local GROUP = "HangarLint"

---The diagnostic namespace name of a linter: its own `name`, as nvim-lint
---reads it, or its key.
---@param name string runtime name
---@return string
local function namespace(name)
  local lint = package.loaded.lint
  local linter = type(lint) == "table" and lint.linters and lint.linters[name]
  if type(linter) == "function" then
    local ok, built = pcall(linter)
    linter = ok and built
  end

  return type(linter) == "table" and linter.name or name
end

---Clear the diagnostics of a linter in each buffer.
---@param name string runtime name
function M.clear(name)
  local id = vim.api.nvim_get_namespaces()[namespace(name)]
  if id then
    vim.diagnostic.reset(id)
  end
end

---@return string[] runtime names of the disabled linters
local function disabled()
  local config = require("hangar.config")
  if not config.configured() or not config.get().integrations.lint then
    return {}
  end

  local names = {}
  for name, enabled in pairs(require("hangar.state").get().linter or {}) do
    if enabled == false then
      table.insert(names, name)
    end
  end

  return require("hangar.order").to_runtime("linter", names)
end

---Clear the result of a run that started before its linter was disabled.
---@param args { data: { diagnostics: vim.Diagnostic[] } }
local function on_change(args)
  local arrived = {}
  for _, diagnostic in ipairs(args.data.diagnostics) do
    local source = vim.diagnostic.get_namespace(diagnostic.namespace).name
    -- Language servers publish often, and never into a linter namespace.
    if not vim.startswith(source, "nvim.lsp.") then
      arrived[source] = true
    end
  end
  if not next(arrived) then
    return
  end

  -- A reset inside this event would hide its own event from other plugins.
  vim.schedule(function()
    for _, name in ipairs(disabled()) do
      if arrived[namespace(name)] then
        M.clear(name)
      end
    end
  end)
end

---@param module? table nvim-lint, while it is still loading
local function sync(module)
  require("hangar.activation").sync("linter", module)
end

---Drop disabled linters from explicit `try_lint` names. Names that the
---registry does not know pass.
---@param names string|string[]|nil
---@return table? arguments that replace the call arguments
local function gate(names, ...)
  sync()
  local config = require("hangar.config")
  if
    names == nil
    or not config.configured()
    or not config.get().integrations.lint
  then
    return nil
  end
  local list = type(names) == "string" and { names } or names
  if type(list) ~= "table" then
    return nil
  end
  local order = require("hangar.order")
  local state = require("hangar.state")
  local kept = {}
  for _, name in ipairs(list) do
    local logical = order.from_runtime("linter", { name })[1] or name
    if state.is_enabled("linter", logical) then
      table.insert(kept, name)
    end
  end
  return vim.F.pack_len(kept, ...)
end

---@param lint table
function M.apply(lint)
  require("hangar.integrations").hook(lint, "try_lint", "before", gate)
  sync(lint)
  vim.api.nvim_create_autocmd("DiagnosticChanged", {
    group = vim.api.nvim_create_augroup(GROUP, { clear = true }),
    desc = "Clear late diagnostics of linters that Hangar disables",
    callback = on_change,
  })
  -- A module that is still loading has published nothing.
  if package.loaded.lint == lint then
    vim.iter(disabled()):each(M.clear)
  end
end

return M
