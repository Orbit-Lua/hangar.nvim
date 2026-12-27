local M = {
  capabilities = { toggle = true, install = true, reorder = false },
}

local function integration()
  local config = require("hangar.config")
  return config.get().integrations.lsp and require("hangar.integrations.lsp")
    or nil
end

---Stop the clients of a server by its runtime name. The stop helper has no
---effect on the backend before the integration's setup, so it serves also
---with `integrations.lsp = false`.
---@param name string
local function stop_clients(name)
  local stop = require("hangar.integrations.lsp").stop
  for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
    stop(client)
  end
end

---Milliseconds to wait for a client before the enable message.
local ATTACH_LIMIT = 1000

---Cancels the pending enable message of a server, by its runtime name.
---@type table<string, fun()>
local pending = {}

---@param name string
local function cancel_message(name)
  if pending[name] then
    pending[name]()
  end
end

---@param name string
---@return boolean
local function attached(name)
  for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
    -- A client that an earlier disable stops can still be attached.
    if not client:is_stopped() and next(client.attached_buffers) then
      return true
    end
  end

  return false
end

---Tell whether an enabled server attached. The server starts asynchronously,
---so wait for its first `LspAttach`, up to the limit. After the limit, claim
---only that no client is attached yet: the server can be slow, fail to start,
---or have no matching buffer.
---@param name string
local function report_attach(name)
  local function report(text)
    vim.notify(name .. " enabled" .. text, vim.log.levels.INFO)
  end
  if attached(name) then
    report(" and attached")
    return
  end

  local autocmd, timer
  local done = false
  ---@return boolean first false when another event already ended the wait
  local function cancel()
    -- The timer can expire in the same event loop turn as `LspAttach`.
    if done then
      return false
    end

    done = true
    pending[name] = nil
    vim.api.nvim_del_autocmd(autocmd)
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end

    return true
  end
  autocmd = vim.api.nvim_create_autocmd("LspAttach", {
    desc = "Report that a server enabled in Hangar attached",
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      if client and client.name == name and cancel() then
        report(" and attached")
      end
    end,
  })
  timer = vim.defer_fn(function()
    if cancel() then
      report(" — not attached to an open buffer yet")
    end
  end, ATTACH_LIMIT)
  pending[name] = cancel
end

---Enable a server at runtime and report the result.
---@param name string runtime name
---@param plugin? string module that starts the client
local function enable(name, plugin)
  local lsp = integration()
  local enabled
  if lsp then
    -- The integration replays only an enable that it dropped.
    enabled = lsp.enable(name) or vim.lsp.is_enabled(name)
  elseif not plugin then
    vim.lsp.enable(name)
    enabled = true
  end

  if enabled then
    report_attach(name)
  elseif plugin then
    vim.notify(
      name .. " enabled — " .. plugin .. " starts its client",
      vim.log.levels.INFO
    )
  else
    vim.notify(
      name .. " enabled in Hangar — your configuration has not enabled it",
      vim.log.levels.INFO
    )
  end
end

---@param opts Hangar.ApplyRuntimeOpts
---@return nil
function M.apply_runtime(opts)
  local name = opts.meta.runtime_name or opts.name
  cancel_message(name)
  if opts.is_enabled then
    enable(name, opts.meta.plugin)
    return
  end

  local lsp = integration()

  if lsp and not opts.meta.plugin then
    lsp.disable(name)
  else
    if not opts.meta.plugin then
      vim.lsp.enable(name, false)
    end
    stop_clients(name)
  end
  vim.notify(name .. " stopped", vim.log.levels.INFO)
end

---Enable an installed server again, so open buffers attach without a reopen.
---Neovim checks the executable at each start, and `vim.lsp.enable` after
---`VimEnter` starts the servers of open buffers. A plugin client starts on its
---own, and a server that the consumer did not enable stays off.
---@param name string
---@param meta Hangar.Definition
function M.after_install(name, meta)
  local runtime_name = meta.runtime_name or name
  if
    meta.plugin
    or not require("hangar.state").is_enabled("lsp", name)
    or not vim.lsp.is_enabled(runtime_name)
  then
    return
  end
  vim.lsp.enable(runtime_name)
end

---The program of a table command. A function command and a plugin client name
---none.
---@param opts Hangar.StatusOpts
---@return string?
function M.command(opts)
  if opts.meta.plugin then
    return nil
  end

  local ok, config = pcall(function()
    return vim.lsp.config[opts.meta.runtime_name or opts.name]
  end)
  local cmd = ok and type(config) == "table" and config.cmd
  if type(cmd) == "table" and type(cmd[1]) == "string" then
    return cmd[1]
  end
end

---Report `no binary` when the configured command is not executable. Neovim
---then refuses to start the server, so it never attaches.
---@param opts Hangar.StatusOpts
---@return boolean
local function missing_executable(opts)
  local program = M.command(opts)
  return program ~= nil and vim.fn.executable(program) == 0
end

---A plugin client has no `vim.lsp.config` entry, so its status counts clients.
---@param opts Hangar.StatusOpts
---@return string, string
function M.entry_status(opts)
  local name = opts.meta.runtime_name or opts.name
  if not opts.meta.plugin and not vim.lsp.is_enabled(name) then
    return "disabled", "DiagnosticError"
  end

  local clients = vim.lsp.get_clients({ name = name })
  if #clients > 0 then
    return "running " .. #clients, "DiagnosticOk"
  elseif missing_executable(opts) then
    return "no binary", "DiagnosticWarn"
  else
    return "idle", "DiagnosticWarn"
  end
end

return M
