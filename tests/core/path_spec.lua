-- The status of tools that Mason did not install, against real files on PATH.
describe("hangar tools from PATH", function()
  local test = require("tests.helpers")
  local windows = package.config:sub(1, 1) == "\\"
  local missing = "__hangar_missing_tool__"
  local prior_path, bin

  ---@param name string
  local function executable(name)
    local path = bin .. "/" .. name .. (windows and ".cmd" or "")
    test.write_file(path, windows and "@exit /b 0" or "#!/bin/sh")
    assert(vim.uv.fs_chmod(path, 493))
    return path
  end

  -- One declaration of a tool for each category, in the form of its backend.
  local declare = {
    lsp = function(cmd)
      vim.lsp.config("probe", { cmd = cmd, filetypes = { "probe" } })
      vim.lsp.enable("probe")
    end,
    formatter = function(cmd)
      package.loaded.conform = {
        formatters_by_ft = { probe = { "probe" } },
        get_formatter_info = function()
          return { command = cmd, available = vim.fn.executable(cmd) == 1 }
        end,
      }
    end,
    linter = function(cmd)
      package.loaded.lint = {
        linters_by_ft = { probe = { "probe" } },
        linters = { probe = { cmd = cmd } },
      }
    end,
    dap = function(adapter)
      package.loaded.dap = {
        adapters = { probe = adapter },
        configurations = { probe = { { type = "probe" } } },
        listeners = { on_config = {} },
      }
    end,
  }

  before_each(function()
    bin = test.temp_dir("bin")
    prior_path = vim.env.PATH
    vim.env.PATH = bin .. (windows and ";" or ":") .. prior_path

    test.configure()
    local lists = { probe = { "probe" } }
    require("hangar").filter("formatter", lists)
    require("hangar").filter("linter", lists)
    require("hangar.mason").package_status = function()
      return false
    end
  end)

  after_each(function()
    vim.lsp.enable("probe", false)
    vim.env.PATH = prior_path
    for _, module in ipairs({ "conform", "lint", "dap" }) do
      package.loaded[module] = nil
    end

    test.cleanup_all()
  end)

  it("needs an executable that proves the tool", function()
    local tool = executable("hangar-probe")
    executable("node")
    executable("python3.12")
    local function resolved()
      return "hangar-probe"
    end

    for _, case in ipairs({
      { "lsp", { "hangar-probe", "--stdio" }, true },
      { "lsp", { tool }, true },
      { "lsp", { missing }, false },
      { "lsp", { "node", "/nonexistent/server.js" }, false },
      { "lsp", { "python3.12", "-m", "server" }, false },
      { "lsp", resolved, false },
      { "formatter", "hangar-probe", true },
      { "formatter", missing, false },
      { "formatter", "node", false },
      { "linter", "hangar-probe", true },
      { "linter", resolved, true },
      { "linter", missing, false },
      { "dap", { type = "executable", command = "hangar-probe" }, true },
      {
        "dap",
        { type = "server", executable = { command = "hangar-probe" } },
        true,
      },
      { "dap", { type = "executable", command = missing }, false },
      { "dap", { type = "server", port = 1 }, false },
      { "dap", resolved, false },
    }) do
      local category, command, available = unpack(case)
      declare[category](command)
      local status = require("hangar.data").health_status(
        category,
        "probe",
        { mason = "probe", ft = { "probe" } }
      )
      local message = category .. " " .. vim.inspect(command)

      assert.equals(
        available and "Available from PATH" or "Not installed",
        status.label,
        message
      )
      assert.equals(
        available and "path" or "missing",
        status.installation,
        message
      )
      assert.equals(not available, status.attention, message)
    end
  end)

  it("keeps a runtime problem of a tool from PATH visible", function()
    executable("hangar-probe")
    declare.linter("hangar-probe")
    test.set_logs("probe", { { level = "ERROR", message = "exit 2" } })
    local meta = { mason = "probe", ft = { "probe" } }
    local status = require("hangar.data").health_status("linter", "probe", meta)

    assert.equals("Failed", status.label)
    assert.equals("path", status.installation)
    assert.is_true(status.attention)
  end)
end)
