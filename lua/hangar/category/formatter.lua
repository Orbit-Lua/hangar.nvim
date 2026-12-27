local M = require("hangar.category.list").new({
  module = "conform",
  field = "formatters_by_ft",
  category = "formatter",
})

local function command_not_found(message)
  return type(message) == "string" and message:match("^Command '.+' not found$")
end

---Conform's own view of a formatter. Its command can depend on the buffer.
---@param conform table
---@param name string
---@param bufnr integer?
---@return table?
local function formatter_info(conform, name, bufnr)
  if type(conform.get_formatter_info) ~= "function" then
    return nil
  end

  local function inspect()
    return conform.get_formatter_info(name, bufnr)
  end
  local ok, info
  if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
    ok, info = pcall(vim.api.nvim_buf_call, bufnr, inspect)
  else
    ok, info = pcall(inspect)
  end

  return ok and type(info) == "table" and info or nil
end

local function executable_status(conform, name, bufnr)
  local info = formatter_info(conform, name, bufnr)
  if
    info
    and info.available == false
    and command_not_found(info.available_msg)
  then
    return "no binary", "DiagnosticError"
  end

  return nil, nil
end

---@param opts Hangar.StatusOpts
---@return string?
function M.command(opts)
  local ok, conform = pcall(require, "conform")
  local info = ok
    and formatter_info(conform, opts.meta.runtime_name or opts.name, opts.bufnr)

  return info and info.command or nil
end

---@param opts Hangar.StatusOpts
---@return string?, string?
function M.entry_status(opts)
  local conform_ok, conform = pcall(require, "conform")
  if not conform_ok then
    return nil, nil
  end

  local wiring_text, wiring_hl = M.wiring_status(opts)
  if wiring_text then
    return wiring_text, wiring_hl
  end

  local executable_text, executable_hl =
    executable_status(conform, opts.meta.runtime_name or opts.name, opts.bufnr)
  if executable_text then
    return executable_text, executable_hl
  end

  return "configured", "DiagnosticOk"
end

return M
