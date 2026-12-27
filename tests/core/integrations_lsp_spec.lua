describe("hangar LSP integration", function()
  local test = require("tests.helpers")
  local manager
  local messages
  -- Load the LSP client modules outside the per-test isolation, which would
  -- otherwise drop them and leave Neovim with two client tables.
  for _, name in ipairs({
    "vim.lsp",
    "vim.lsp.client",
    "vim.lsp.rpc",
    "vim.lsp.log",
  }) do
    require(name)
  end

  ---An in-process server that answers initialize and shutdown.
  local function server()
    return function(dispatchers)
      local closing = false
      return {
        request = function(method, _, callback)
          if method == "initialize" then
            callback(nil, { capabilities = {} })
          elseif method == "shutdown" then
            callback(nil, nil)
          end
          return true, 1
        end,
        notify = function(method)
          if method == "exit" then
            closing = true
            dispatchers.on_exit(0, 15)
          end
          return true
        end,
        is_closing = function()
          return closing
        end,
        terminate = function()
          closing = true
        end,
      }
    end
  end

  ---An in-process server that answers shutdown and then ignores `exit`, as
  ---some servers do. Only a forced stop ends it.
  local function stubborn_server()
    return function(dispatchers)
      local closing = false
      return {
        request = function(method, _, callback)
          if method == "initialize" then
            callback(nil, { capabilities = {} })
          elseif method == "shutdown" then
            callback(nil, nil)
          end
          return true, 1
        end,
        notify = function()
          return true
        end,
        is_closing = function()
          return closing
        end,
        terminate = function()
          closing = true
          dispatchers.on_exit(0, 15)
        end,
      }
    end
  end

  ---@param saved table<string, boolean> saved LSP enablement
  ---@param opts? Hangar.Options
  local function configure(saved, opts)
    local path = test.temp_dir("lsp-state") .. "/tools.json"
    test.write_file(path, vim.json.encode({ lsp = saved }))
    require("hangar").setup(vim.tbl_extend("force", {
      registry = {
        lsp = {
          logical_ls = { runtime_name = "aliased_ls" },
          plugin_ls = { plugin = "fixture_plugin" },
          installed_ls = { mason = "installed-ls" },
        },
      },
      state_path = function()
        return path
      end,
    }, opts or {}))
    require("hangar.state").reset()
    manager = require("hangar.manager")
  end

  local function toggle(name)
    local result
    manager.toggle({ category = "lsp", name = name }, function(ok, err)
      result = { ok, err }
    end)
    return result
  end

  before_each(function()
    messages = {}
    vim.notify = function(message)
      table.insert(messages, message)
    end
    for _, name in ipairs({ "gated_ls", "open_ls", "aliased_ls" }) do
      vim.lsp.config(name, { cmd = server(), filetypes = { "hangartest" } })
    end
  end)

  after_each(function()
    for _, client in ipairs(vim.lsp.get_clients()) do
      client:stop(true)
    end
    vim.lsp.enable({ "gated_ls", "open_ls", "aliased_ls" }, false)
    test.cleanup_all()
  end)

  it("drops an enable of a disabled server and replays it on toggle", function()
    configure({ gated_ls = false })
    vim.lsp.enable({ "gated_ls", "open_ls" })
    assert.is_false(vim.lsp.is_enabled("gated_ls"))
    assert.is_true(vim.lsp.is_enabled("open_ls"))
    assert.is_not_nil(require("hangar.catalog").get("lsp", "gated_ls"))

    assert.same({ true }, toggle("gated_ls"))
    assert.is_true(vim.lsp.is_enabled("gated_ls"))
    assert.same({ true }, toggle("gated_ls"))
    assert.is_false(vim.lsp.is_enabled("gated_ls"))
  end)

  it("never enables a server that the consumer did not enable", function()
    configure({ gated_ls = false })
    assert.same({ true }, toggle("gated_ls"))
    assert.is_false(vim.lsp.is_enabled("gated_ls"))
  end)

  it(
    "disables an enabled server at setup and replays it when turned off",
    function()
      vim.lsp.enable("aliased_ls")
      configure({ logical_ls = false })
      assert.is_false(vim.lsp.is_enabled("aliased_ls"))

      configure({ logical_ls = false }, { integrations = { lsp = false } })
      assert.is_true(vim.lsp.is_enabled("aliased_ls"))
      vim.lsp.enable("gated_ls")
      assert.is_true(vim.lsp.is_enabled("gated_ls"))
    end
  )

  ---Enable a server that ignores `exit`, attach it, then disable it.
  local function disable_stubborn()
    vim.lsp.config(
      "stubborn_ls",
      { cmd = stubborn_server(), filetypes = { "hangartest" } }
    )
    vim.lsp.enable("stubborn_ls")
    local buffer = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(buffer, test.temp_dir("lsp-stop") .. "/a.test")
    vim.bo[buffer].filetype = "hangartest"
    assert.is_true(vim.wait(2000, function()
      return #vim.lsp.get_clients({ bufnr = buffer, name = "stubborn_ls" }) == 1
    end))

    assert.same({ true }, toggle("stubborn_ls"))
    local stopped = vim.wait(3000, function()
      return #vim.lsp.get_clients({ name = "stubborn_ls" }) == 0
    end)
    vim.lsp.enable("stubborn_ls", false)
    assert.is_true(stopped, "the client of a disabled server still runs")
  end

  it("stops a disabled server that ignores exit", function()
    configure({})
    disable_stubborn()
  end)

  it(
    "stops a disabled server that ignores exit without the integration",
    function()
      configure({}, { integrations = { lsp = false } })
      disable_stubborn()
    end
  )

  ---Open a listed buffer that the `gated_ls` configuration matches.
  local function open_matching_buffer()
    local buffer = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(buffer, test.temp_dir("lsp-message") .. "/a.test")
    vim.bo[buffer].filetype = "hangartest"
  end

  ---@param name string
  ---@return boolean
  local function has_client(name)
    for _, client in ipairs(vim.lsp.get_clients({ name = name })) do
      -- A client that an earlier test stopped can stay in the list.
      if not client:is_stopped() then
        return true
      end
    end

    return false
  end

  for _, case in ipairs({
    {
      situation = "a client attaches to an open buffer",
      name = "gated_ls",
      consumer = true,
      open = true,
      attached = true,
      message = "gated_ls enabled and attached",
    },
    {
      -- Without the integration, the server runs although its saved state is
      -- off, so the toggle causes no new LspAttach.
      situation = "a client was attached before the toggle",
      name = "gated_ls",
      consumer = true,
      open = true,
      attached = true,
      options = { integrations = { lsp = false } },
      message = "gated_ls enabled and attached",
    },
    {
      situation = "no open buffer matches",
      name = "gated_ls",
      consumer = true,
      attached = false,
      message = "gated_ls enabled — not attached to an open buffer yet",
    },
    {
      situation = "the configuration never enabled the server",
      name = "gated_ls",
      open = true,
      attached = false,
      message = "gated_ls enabled in Hangar — your configuration has not enabled it",
    },
    {
      situation = "a plugin starts the client",
      name = "plugin_ls",
      open = true,
      attached = false,
      message = "plugin_ls enabled — fixture_plugin starts its client",
    },
  }) do
    it("reports a true enable message when " .. case.situation, function()
      configure({ [case.name] = false }, case.options)
      if case.consumer then
        vim.lsp.enable(case.name)
      end

      if case.open then
        open_matching_buffer()
      end

      assert.same({ true }, toggle(case.name))
      vim.wait(3000, function()
        return #messages > 0
      end)
      assert.same({ case.message }, messages)
      assert.equals(case.attached, has_client(case.name))
    end)
  end

  it("drops a pending enable message when the server is disabled", function()
    configure({ gated_ls = false })
    vim.lsp.enable("gated_ls")
    assert.same({ true }, toggle("gated_ls"))
    assert.same({ true }, toggle("gated_ls"))
    vim.wait(1500, function()
      return #messages > 1
    end)
    assert.same({ "gated_ls stopped" }, messages)
  end)

  it("attaches an installed server to an open buffer", function()
    configure({})
    local missing = { "__hangar_missing_server__" }
    vim.lsp.config(
      "installed_ls",
      { cmd = missing, filetypes = { "hangartest" } }
    )
    vim.lsp.enable("installed_ls")
    local buffer = vim.api.nvim_create_buf(true, false)
    vim.api.nvim_buf_set_name(buffer, test.temp_dir("lsp-install") .. "/a.test")
    vim.bo[buffer].filetype = "hangartest"
    assert.same({}, vim.lsp.get_clients({ name = "installed_ls" }))

    local mason = require("hangar.mason")
    local prior_install = mason.install
    mason.install = function(package_name, on_done)
      assert.equals("installed-ls", package_name)
      vim.lsp.config("installed_ls", { cmd = server() })
      on_done(true)
      return true
    end
    local result
    local ok, err = pcall(manager.install, {
      category = "lsp",
      name = "installed_ls",
    }, function(success, install_err)
      result = { success, install_err }
    end)
    mason.install = prior_install
    assert.is_true(ok, err)
    assert.same({ true }, result)
    assert.is_true(vim.wait(2000, function()
      return #vim.lsp.get_clients({ bufnr = buffer, name = "installed_ls" })
        == 1
    end))
    vim.lsp.enable("installed_ls", false)
  end)

  it("stops a disabled plugin client when it attaches", function()
    configure({ plugin_ls = false })
    local buffer = vim.api.nvim_create_buf(true, false)
    local id = vim.lsp.start(
      { name = "plugin_ls", cmd = server(), root_dir = vim.uv.cwd() },
      { bufnr = buffer }
    )
    assert.is_truthy(id)
    assert.is_true(vim.wait(2000, function()
      return #vim.lsp.get_clients({ name = "plugin_ls" }) == 0
    end))

    configure({ plugin_ls = true })
    vim.lsp.start(
      { name = "plugin_ls", cmd = server(), root_dir = vim.uv.cwd() },
      { bufnr = buffer }
    )
    vim.wait(200)
    local snapshot = manager.snapshot({ category = "lsp", scope = "states" })
    local status
    for _, tool in ipairs(snapshot.tools) do
      if tool.name == "plugin_ls" then
        status = tool.health_status.runtime
      end
    end
    assert.equals("Running 1", status)
  end)
end)
