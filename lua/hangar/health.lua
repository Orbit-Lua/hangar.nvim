local M = {}

---@param tool any
---@param command_field? string
---@return string? cmd, string? err
function M.resolve_cmd(tool, command_field)
  command_field = command_field or "cmd"
  -- nvim-lint accepts factories that build the linter for the current buffer.
  if type(tool) == "function" then
    local ok, built = pcall(tool)
    if not ok then
      return nil, "definition failed: " .. tostring(built)
    end
    tool = built
  end
  if type(tool) ~= "table" or not tool[command_field] then
    return nil, nil
  end

  local cmd = tool[command_field]
  if type(cmd) == "function" then
    local ok, resolved = pcall(cmd)
    if not ok then
      return nil, "command resolution failed: " .. tostring(resolved)
    end
    cmd = resolved
  end

  if type(cmd) ~= "string" or cmd == "" then
    return nil, nil
  end

  return cmd, nil
end

---@param tool any
---@param command_field? string
---@return string? message, string? cmd
function M.executable_error(tool, command_field)
  local cmd, err = M.resolve_cmd(tool, command_field)
  if err then
    return err, nil
  end
  if cmd and vim.fn.executable(cmd) ~= 1 then
    return "binary not found: " .. cmd, cmd
  end
  return nil, cmd
end

-- Programs that run many tools. Such a program on PATH says nothing about the
-- tool that its arguments name. `deno` stays out: `deno lsp` and `deno fmt`
-- are tools of deno itself.
local interpreters = {}
for name in
  ([[
    bash bun bundle bunx cmd docker dotnet env fish java julia lua luajit mono
    node nodejs npm npx nvim perl php pipx pnpm podman powershell pwsh py
    python r rscript ruby rustup sh uv uvx yarn zsh
  ]]):gmatch("%S+")
do
  interpreters[name] = true
end

---Tell whether a command proves that its tool is available from `PATH`: it
---resolves there, and it is no interpreter of another program.
---@param cmd any
---@return boolean
function M.on_path(cmd)
  if type(cmd) ~= "string" or cmd == "" then
    return false
  end

  local path = vim.fs.normalize(cmd)
  local base = vim.fs.basename(path)
  local name = base:lower():gsub("%.%a+$", ""):gsub("[%d.]+$", "")
  if interpreters[name] then
    return false
  end

  local found = vim.fn.exepath(base)
  -- A command with a directory counts only when PATH leads to the same file.
  return found ~= "" and (path == base or vim.fs.normalize(found) == path)
end

return M
