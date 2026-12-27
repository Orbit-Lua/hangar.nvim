-- The diagnostics that real nvim-lint runs leave after a toggle in Hangar.
describe("the diagnostics of a disabled linter", function()
  local test = require("tests.helpers")
  local lint, release, parsed, lsp, buffers

  -- A linter that is this Neovim with a script. It waits for the release file.
  -- It writes through io.stdout, because `print` goes to stderr in Neovim 0.12.0.
  ---@param name string namespace of its diagnostics
  ---@param script string
  local function linter(name, script)
    return {
      name = name,
      cmd = vim.v.progpath,
      args = { "--clean", "--headless", "-l", script },
      append_fname = false,
      stdin = false,
      parser = function()
        parsed[name] = (parsed[name] or 0) + 1
        return { { lnum = 0, col = 0, message = name } }
      end,
    }
  end

  ---@param integration boolean
  local function setup(integration)
    local root = test.temp_dir("linter")
    release = root .. "/release"
    local script = root .. "/linter.lua"
    test.write_file(
      script,
      ("vim.wait(20000, function() return vim.uv.fs_stat(%q) ~= nil end, 10)\nio.stdout:write('done')"):format(
        release
      )
    )
    test.write_file(release, "")
    vim.opt.runtimepath:append(test.plugin_path("nvim-lint"))
    require("hangar").setup({
      integrations = { lint = integration },
      registry = {
        linter = {
          -- The logical, the backend and the namespace name all differ.
          probe = { runtime_name = "probe_cli", ft = { "probe" } },
          other = { ft = { "probe" } },
        },
      },
      state_path = function()
        return root .. "/tools.json"
      end,
    })
    lint = require("lint")
    lint.linters.probe_cli = linter("Probe", script)
    lint.linters.other = function()
      return linter("other", script)
    end
    lint.linters_by_ft = { probe = { "probe_cli", "other" } }
    parsed = {}
    lsp = vim.api.nvim_create_namespace("nvim.lsp.probe.1")
    buffers = {}

    for index = 1, 2 do
      buffers[index] = vim.api.nvim_create_buf(true, false)
      vim.bo[buffers[index]].filetype = "probe"
      vim.diagnostic.set(
        lsp,
        buffers[index],
        { { lnum = 0, col = 0, message = "lsp" } }
      )
    end
  end

  ---@param names? string|string[]
  local function run(names)
    for _, buf in ipairs(buffers) do
      vim.api.nvim_buf_call(buf, function()
        lint.try_lint(names)
      end)
    end
  end

  ---@param name string
  ---@param count integer
  local function wait_parsed(name, count)
    assert.is_true(vim.wait(15000, function()
      return (parsed[name] or 0) >= count
    end, 10))
    -- The result of a run can arrive in a later turn of the event loop.
    vim.wait(100)
  end

  ---@return string[] messages in each buffer
  local function shown()
    return vim.tbl_map(function(buf)
      local messages = vim.tbl_map(function(diagnostic)
        return diagnostic.message
      end, vim.diagnostic.get(buf))
      table.sort(messages)
      return table.concat(messages, " ")
    end, buffers)
  end

  local function toggle()
    local result
    require("hangar.manager").toggle(
      { category = "linter", name = "probe" },
      function(ok, err)
        result = { ok, err }
      end
    )
    assert.same({ true }, result)
  end

  after_each(function()
    test.write_file(release, "")
    vim.wait(15000, function()
      return #lint.get_running() == 0
    end, 10)
    package.loaded.lint = nil
    test.cleanup_all()
  end)

  it("go at once, and those of other sources stay", function()
    setup(true)
    run()
    wait_parsed("Probe", 2)
    wait_parsed("other", 2)
    assert.same({ "Probe lsp other", "Probe lsp other" }, shown())

    toggle()
    assert.same({ "lsp other", "lsp other" }, shown())

    toggle()
    run()
    wait_parsed("Probe", 4)
    assert.same({ "Probe lsp other", "Probe lsp other" }, shown())
  end)

  it("do not come back from a run that ends later", function()
    setup(true)
    vim.fn.delete(release)
    run()
    toggle()
    test.write_file(release, "")
    wait_parsed("Probe", 2)
    wait_parsed("other", 2)

    assert.same({ "lsp other", "lsp other" }, shown())
  end)

  it("go at a setup that finds the linter disabled", function()
    setup(true)
    run()
    wait_parsed("Probe", 2)
    wait_parsed("other", 2)
    local options = require("hangar.config").get()
    local path = options.state_path()
    test.write_file(path, vim.json.encode({ linter = { probe = false } }))
    require("hangar").setup({
      registry = options.registry,
      state_path = options.state_path,
    })

    assert.same({ "lsp other", "lsp other" }, shown())
  end)

  it("go without the integration, which allows an explicit run", function()
    setup(false)
    run()
    wait_parsed("Probe", 2)
    wait_parsed("other", 2)
    toggle()
    assert.same({ "lsp other", "lsp other" }, shown())

    run("probe_cli")
    wait_parsed("Probe", 4)
    assert.same({ "Probe lsp other", "Probe lsp other" }, shown())
  end)
end)
