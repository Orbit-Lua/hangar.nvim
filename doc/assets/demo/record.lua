-- Record the README GIF from a pushed commit, in a disposable session.
-- Usage: nvim -l doc/assets/demo/record.lua [--out DIR] [--rehearse]
-- See README.md in this directory.
local uv = vim.uv
local DEMO = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")
local ASSETS = vim.fs.dirname(DEMO)
local REPO = vim.fs.dirname(vim.fs.dirname(ASSETS))

-- The font comes from this nixpkgs revision. README.md takes the tools from it.
local NIXPKGS = "github:NixOS/nixpkgs/9166c1c574e359658c018c4a8a852ded7e553a18"
local NVIM_VERSION = "NVIM v0.12.6"
local FONT = { family = "FiraCode Nerd Font", package = "nerd-fonts.fira-code" }
local TOOLS = { "nvim", "lua-language-server", "stylua" }
-- The dependencies of the session, by their names in scripts/deps.lua.
local DEPENDENCIES = { "nui.nvim", "conform.nvim" }
local ACCOUNT = "demo"
local HOME = "/home/" .. ACCOUNT
local HOST = "demo"
local PROJECT = HOME .. "/project"
local FIXTURE = { ".luarc.json", "greet.lua" }
local STATE = ".local/share/nvim/hangar.json"
local COMMANDS = { "nvim greet.lua", "nvim greet.lua" }
local GIF = {
  name = "demo.gif",
  width = 1280,
  height = 720,
  seconds = 35,
  bytes = 2000000,
}
local ENTER = [[Type 'source "$HANGAR_DEMO_ENTER"']]
local GIF_FILTER = "fps=15,split[a][b];"
  .. "[a]palettegen=max_colors=256:stats_mode=full[p];"
  .. "[b][p]paletteuse=dither=none:diff_mode=rectangle"
local PACK = ".local/share/nvim/site/pack/demo/start/"

-- Each session shell has this prompt and writes one status line for each
-- command. Without HISTFILE unset, the first prompt repeats a command of an
-- earlier shell.
-- luacheck: push ignore 631
local BASHRC = [[
PS1='$ '
unset HISTFILE
PROMPT_COMMAND='s=$?; printf "%s\t%s\n" "$s" "$(HISTTIMEFORMAT= history 1 | sed "s/^ *[0-9]* *//")" >>"$HANGAR_DEMO_STATUS"'
]]
-- luacheck: pop

---Stop the run. The caller removes the work directory and publishes nothing.
---@param gate string
---@param message string
local function reject(gate, message)
  error({ rejected = gate .. " gate: " .. message }, 0)
end

---@param path string
---@return string
local function read(path)
  local file = assert(io.open(path, "rb"))
  local text = file:read("*a")
  file:close()
  return text
end

---@param path string
---@param text string
local function write(path, text)
  local file = assert(io.open(path, "wb"))
  file:write(text)
  file:close()
end

---Run one command. Return its trimmed output, its status and its error text.
---A failure stops the run in the named gate, unless the gate is false.
---@param argv string[]
---@param gate string|false
---@param opts? {cwd?: string, env?: table<string, string>}
---@return string output
---@return integer code
---@return string stderr
local function run(argv, gate, opts)
  opts = opts or {}
  local result =
    vim.system(argv, { cwd = opts.cwd, env = opts.env, text = true }):wait()
  local stdout, stderr = result.stdout or "", result.stderr or ""
  if result.code ~= 0 and gate then
    io.stderr:write(stdout, stderr)
    reject(gate, table.concat(argv, " ") .. " failed")
  end

  return vim.trim(stdout), result.code, stderr
end

---The argv that runs a command inside the session of a work directory.
---@param root string
---@param argv string[]
---@return string[]
local function session_argv(root, argv)
  -- The PID namespace ends each language server with the session. The network
  -- namespace has no interface but loopback.
  local enter = {
    "unshare",
    "--map-root-user",
    "--mount",
    "--uts",
    "--net",
    "--pid",
    "--fork",
    "--kill-child",
    "--mount-proc",
    "--",
  }
  -- A copy in the work directory: the transcript then names no path of the
  -- maintainer.
  local script = vim.fs.joinpath(root, "record.lua")
  vim.list_extend(
    enter,
    { uv.fs_realpath(vim.v.progpath), "-l", script, "--enter", root, "--" }
  )
  return vim.list_extend(enter, argv)
end

---Run one command inside the session.
---@param root string
---@param argv string[]
---@param gate string|false
---@return string output
---@return integer code
local function session(root, argv, gate)
  return run(session_argv(root, argv), gate)
end

---The caller's PATH as the session sees it: resolved, and without the hidden
---home.
---@return string
local function session_path()
  local entries = {}
  for _, entry in ipairs(vim.split(vim.env.PATH or "", ":", { plain = true })) do
    local real = uv.fs_realpath(entry)
    if
      real
      and not vim.startswith(real, "/home/")
      and not vim.list_contains(entries, real)
    then
      entries[#entries + 1] = real
    end
  end

  return table.concat(entries, ":")
end

---Become the session, then run a command in it. This runs in new user, mount,
---UTS, network and PID namespaces: a private /tmp, an empty /home that holds
---only the account `demo`, and the host name `demo`. So no command of the
---session can read or show the maintainer's home, account or host name. Lua
---has no API for these calls; LuaJIT FFI has.
---@param root string
---@param argv string[]
local function enter(root, argv)
  local ffi = require("ffi")
  ffi.cdef([[
    int mount(const char *source, const char *target, const char *type,
              unsigned long flags, const void *data);
    int sethostname(const char *name, size_t length);
    int clearenv(void);
    int setenv(const char *name, const char *value, int overwrite);
    int chdir(const char *path);
    int execvp(const char *file, const char *const argv[]);
  ]])
  local bind = 4096 -- MS_BIND
  local environment = {
    HOME = HOME,
    USER = ACCOUNT,
    LOGNAME = ACCOUNT,
    SHELL = assert(
      uv.fs_realpath(vim.fn.exepath("bash")),
      "bash is not on PATH"
    ),
    PATH = session_path(),
    TERM = vim.env.TERM or "xterm-256color",
    COLORTERM = "truecolor",
    LANG = "C.UTF-8",
    HANGAR_DEMO_STATUS = vim.fs.joinpath(root, "status"),
  }
  assert(ffi.C.mount("tmpfs", "/tmp", "tmpfs", 0, nil) == 0, "cannot hide /tmp")
  assert(
    ffi.C.mount("tmpfs", "/home", "tmpfs", 0, nil) == 0,
    "cannot hide /home"
  )
  assert(uv.fs_mkdir(HOME, 493))
  assert(
    ffi.C.mount(vim.fs.joinpath(root, "home"), HOME, nil, bind, nil) == 0,
    "cannot bind"
  )
  assert(ffi.C.sethostname(HOST, #HOST) == 0, "cannot set the host name")
  assert(ffi.C.clearenv() == 0)
  for name, value in pairs(environment) do
    assert(ffi.C.setenv(name, value, 1) == 0)
  end

  assert(ffi.C.chdir(HOME) == 0)
  local list = ffi.new("const char *[?]", #argv + 1)
  for index, value in ipairs(argv) do
    list[index - 1] = value
  end

  ffi.C.execvp(argv[1], list)
  error("cannot run " .. argv[1])
end

---Reject a tape that types anything before its hidden line enters the
---session. Return the tape's font family.
---@return string
local function check_tape()
  local tape = read(vim.fs.joinpath(DEMO, "demo.tape"))
  local hidden = false
  for line in vim.gsplit(tape, "\n") do
    if line == "Hide" or line == "Show" then
      hidden = line == "Hide"
    elseif vim.startswith(line, "Type") then
      if line ~= ENTER or not hidden then
        reject("Tape", "demo.tape must enter the session first, hidden")
      end

      return tape:match('\nSet FontFamily "([^"]*)"') or ""
    end
  end

  reject("Tape", "demo.tape never enters the session")
  return ""
end

---The commit to record: a clean worktree whose HEAD is on origin/main.
---@param rehearse boolean
---@return string sha
local function source_commit(rehearse)
  if run({ "git", "-C", REPO, "status", "--porcelain" }, "Source") ~= "" then
    reject("Source", "the worktree is dirty; commit first")
  end

  local _, code = run(
    { "git", "-C", REPO, "merge-base", "--is-ancestor", "HEAD", "origin/main" },
    false
  )
  if code ~= 0 and not rehearse then
    reject("Source", "HEAD is not on origin/main; push the recorder first")
  end

  return (run({ "git", "-C", REPO, "rev-parse", "HEAD" }, "Source"))
end

---Write a fontconfig file that knows only the pinned font. Return its path.
---@param root string
---@param family string the font family of the tape
---@return string
local function pin_font(root, family)
  if family ~= FONT.family then
    reject(
      "Font",
      ("the tape uses %q, not the pinned %q"):format(family, FONT.family)
    )
  end

  local store = run({
    "nix",
    "build",
    "--no-link",
    "--print-out-paths",
    NIXPKGS .. "#" .. FONT.package,
  }, "Font")
  local config = vim.fs.joinpath(root, "fonts.conf")
  write(
    config,
    table.concat({
      '<?xml version="1.0"?>',
      '<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">',
      "<fontconfig>",
      "  <dir>" .. store .. "/share/fonts</dir>",
      "  <cachedir>" .. vim.fs.joinpath(root, "fontcache") .. "</cachedir>",
      "</fontconfig>",
      "",
    }, "\n")
  )
  for _, style in ipairs({ "Regular", "Bold" }) do
    local found = run({
      "fc-match",
      "--format",
      "%{family[0]}\t%{file}",
      FONT.family .. ":style=" .. style,
    }, "Font", { env = { FONTCONFIG_FILE = config } })
    local name, file = found:match("^(.-)\t(.*)$")
    if name ~= FONT.family or not vim.startswith(file or "", store .. "/") then
      reject(
        "Font",
        ("%s %s resolves to %s, outside the pinned font"):format(
          FONT.family,
          style,
          found
        )
      )
    end

    print(("fc-match %s:style=%s -> %s"):format(FONT.family, style, file))
  end

  return config
end

---The plugin checkouts in the session home.
---@param root string
---@return table<string, string>
local function checkouts(root)
  local pack = vim.fs.joinpath(root, "home", PACK)
  local paths = { ["hangar.nvim"] = pack .. "hangar.nvim" }
  for _, name in ipairs(DEPENDENCIES) do
    paths[name] = pack .. name
  end
  return paths
end

---Reject a plugin checkout with a change.
---@param root string
---@param moment string
local function require_clean_trees(root, moment)
  for name, path in pairs(checkouts(root)) do
    local status = run({ "git", "-C", path, "status", "--porcelain" }, false)
    if status ~= "" then
      reject(
        "Clean trees",
        ("the %s checkout is dirty %s:\n%s"):format(name, moment, status)
      )
    end
  end
end

---Reject a project that differs from the fixture: another file, a changed
---fixture file, or a saved state before the tape.
---@param root string
---@param fixture string
---@param before boolean
local function check_project(root, fixture, before)
  local moment = before and "before" or "after"
  local home = vim.fs.joinpath(root, "home")
  local project = vim.fs.joinpath(home, vim.fs.basename(PROJECT))
  local names = {}
  for name in vim.fs.dir(project) do
    names[#names + 1] = name
  end
  table.sort(names)
  if not vim.deep_equal(names, FIXTURE) then
    reject(
      "Project",
      ("~/project holds %s %s the tape"):format(
        table.concat(names, ", "),
        moment
      )
    )
  end

  for _, name in ipairs(FIXTURE) do
    local path = vim.fs.joinpath(project, name)
    if read(path) ~= read(vim.fs.joinpath(fixture, name)) then
      reject(
        "Project",
        ("%s differs from the fixture %s the tape"):format(name, moment)
      )
    end
  end

  if before and uv.fs_stat(vim.fs.joinpath(home, STATE)) then
    reject("Project", "a state file exists before the tape")
  end
end

---Fetch one dependency at the commit that scripts/deps.lua of the clone pins.
---@param clone string
---@param name string
---@param path string
local function fetch_dependency(clone, name, path)
  -- The demo shows the pair of dependencies that the tests use.
  local deps = read(vim.fs.joinpath(clone, "scripts", "deps.lua"))
  local entry = deps:match('name = "' .. vim.pesc(name) .. '",(.-)}')
  local url = entry and entry:match('url = "([^"]+)"')
  local commit = entry and entry:match('commit = "(%x+)"')
  if not url or not commit or #commit ~= 40 then
    reject("Plugins", "scripts/deps.lua pins no full commit of " .. name)
  end

  run({ "git", "init", "--quiet", path }, "Plugins")
  local fetch = { "git", "-C", path, "fetch", "--quiet", "--depth", "1" }
  local _, code, stderr = run(vim.list_extend(fetch, { url, commit }), false)
  if code ~= 0 then
    reject(
      "Plugins",
      ("cannot fetch %s at %s: %s"):format(name, commit, vim.trim(stderr))
    )
  end
  run({ "git", "-C", path, "checkout", "--quiet", "FETCH_HEAD" }, "Plugins")
  if run({ "git", "-C", path, "rev-parse", "HEAD" }, "Plugins") ~= commit then
    reject("Plugins", ("the %s checkout is not at %s"):format(name, commit))
  end
end

---Create the session home: the three plugins as packages, the fixture
---configuration and the fixture project. Return the fixture project of the
---clone.
---@param root string
---@param sha string
---@return string
local function prepare(root, sha)
  local home = vim.fs.joinpath(root, "home")
  local plugins = checkouts(root)
  local clone = plugins["hangar.nvim"]
  assert(vim.fn.mkdir(vim.fs.dirname(clone), "p") == 1)
  assert(vim.fn.mkdir(vim.fs.joinpath(home, ".config", "nvim"), "p") == 1)
  write(vim.fs.joinpath(home, ".bashrc"), BASHRC)

  -- A local clone hard-links objects, which fails across file systems.
  run({ "git", "clone", "--quiet", "--no-hardlinks", REPO, clone }, "Plugins")
  -- The remote holds a path of the maintainer.
  run({ "git", "-C", clone, "remote", "remove", "origin" }, "Plugins")
  if run({ "git", "-C", clone, "rev-parse", "HEAD" }, "Plugins") ~= sha then
    reject("Plugins", "the hangar.nvim checkout is not at " .. sha)
  end
  for _, name in ipairs(DEPENDENCIES) do
    fetch_dependency(clone, name, plugins[name])
  end

  local demo = vim.fs.joinpath(clone, "doc", "assets", "demo", "fixture")
  assert(
    uv.fs_copyfile(
      vim.fs.joinpath(demo, "init.lua"),
      vim.fs.joinpath(home, ".config", "nvim", "init.lua")
    )
  )
  local fixture = vim.fs.joinpath(demo, "project")
  local project = vim.fs.joinpath(home, vim.fs.basename(PROJECT))
  assert(vim.fn.mkdir(project, "p") == 1)
  for _, name in ipairs(FIXTURE) do
    assert(
      uv.fs_copyfile(
        vim.fs.joinpath(fixture, name),
        vim.fs.joinpath(project, name)
      )
    )
  end

  local found = session(
    root,
    { "bash", "-c", "command -v " .. table.concat(TOOLS, " ") },
    false
  )
  local paths = vim.split(found, "\n", { trimempty = true })
  if
    #paths ~= #TOOLS
    or not vim.iter(paths):all(function(path)
      return vim.startswith(path, "/nix/store/")
    end)
  then
    reject(
      "Tools",
      "each of "
        .. table.concat(TOOLS, ", ")
        .. " must come from /nix/store: "
        .. found:gsub("\n", ", ")
    )
  end
  local version = session(root, { "nvim", "--version" }, "Tools")
  if not vim.startswith(version, NVIM_VERSION .. "\n") then
    reject("Tools", ("the session runs %s"):format(version:match("^[^\n]*")))
  end

  return fixture
end

---Run the tape in VHS. Return its GIF, reduced to its published form.
---@param root string
---@param fontconfig string
---@return string gif
local function render(root, fontconfig)
  local frames = vim.fs.joinpath(root, "demo.vhs.gif")
  local gif = vim.fs.joinpath(root, GIF.name)
  local path = vim.fs.joinpath(root, "demo.tape")
  write(
    path,
    ('Output "%s"\n%s'):format(frames, read(vim.fs.joinpath(DEMO, "demo.tape")))
  )
  local command = table.concat(
    vim.tbl_map(
      vim.fn.shellescape,
      session_argv(root, { "bash", "-c", "cd " .. PROJECT .. " && exec bash" })
    ),
    " "
  )
  local transcript = vim.fs.joinpath(root, "transcript")
  local script = "script --quiet --flush --append --command %s %s\n"
  write(
    vim.fs.joinpath(root, "enter.sh"),
    script:format(vim.fn.shellescape(command), vim.fn.shellescape(transcript))
  )
  local environment = {
    FONTCONFIG_FILE = fontconfig,
    HANGAR_DEMO_ENTER = vim.fs.joinpath(root, "enter.sh"),
  }
  local output, code, stderr = run(
    { "vhs", "--quiet", path },
    false,
    { cwd = root, env = environment }
  )
  if code ~= 0 then
    reject("Beats", vim.trim(output .. "\n" .. stderr))
  end
  run({
    "ffmpeg",
    "-v",
    "error",
    "-y",
    "-i",
    frames,
    "-filter_complex",
    GIF_FILTER,
    gif,
  }, "Budget")
  return gif
end

---A transcript as text, without terminal controls.
---@param raw string
---@return string
local function clean(raw)
  raw = raw:gsub("\27%][^\7\27]*\7", ""):gsub("\27%][^\7\27]*\27\\", "")
  raw = raw:gsub("\27%[[0-?]*[ -/]*[@-~]", "")
  return (
    raw:gsub("\27[()][0-9A-Za-z]", ""):gsub("\27[=>78]", ""):gsub("%z", "")
  )
end

---Each maintainer identifier that a cleaned transcript holds.
---@param text string
---@param account string
---@param hostname string
---@return string[]
local function identifiers(text, account, hostname)
  local found = {}
  local lower = text:lower()
  local fixed = {
    "-dirty",
    "/home/" .. account,
    "c:\\users\\" .. account,
    account .. "@",
    "@" .. hostname,
  }
  for _, needle in ipairs(fixed) do
    if lower:find(needle:lower(), 1, true) then
      found[#found + 1] = needle
    end
  end

  for address in text:gmatch("[%w.+-]+@[%w-]+%.[%w.-]*%a%a") do
    if not vim.startswith(address, "git@") then
      found[#found + 1] = address
    end
  end

  return found
end

---Accept only the expected commands, each with status 0.
---@param status string
local function check_statuses(status)
  local ran = {}
  for line in vim.gsplit(status, "\n", { trimempty = true }) do
    local code, command = line:match("^(%d+)\t(.*)$")
    -- The first prompt of a shell writes a line without a command.
    if command ~= "" and command ~= "clear" then
      if code ~= "0" then
        reject("Statuses", ("`%s` ended with status %s"):format(command, code))
      end

      ran[#ran + 1] = command
    end
  end

  if not vim.deep_equal(ran, COMMANDS) then
    reject(
      "Statuses",
      "the recorded commands differ from the tape: " .. table.concat(ran, "; ")
    )
  end
end

---Reject a story that did not happen. The saved state must hold the server
---and the formatter as disabled, and nothing else.
---@param root string
local function check_story(root)
  local path = vim.fs.joinpath(root, "home", STATE)
  local ok, saved = pcall(function()
    return vim.json.decode(read(path))
  end)
  if not ok or type(saved) ~= "table" then
    reject("Story", "no saved state in ~/" .. STATE)
  end

  local function empty(key)
    return saved[key] == nil
      or (type(saved[key]) == "table" and next(saved[key]) == nil)
  end
  local expected = {
    lsp = { lua_ls = false },
    formatter = { stylua = false },
  }
  local others =
    { "dap", "linter", "parser", "formatter_order", "linter_order" }
  local same = vim.deep_equal(saved.lsp, expected.lsp)
    and vim.deep_equal(saved.formatter, expected.formatter)
    and vim.iter(others):all(empty)
  if not same then
    reject("Story", "the saved state differs from the story: " .. read(path))
  end
end

---Reject the GIF outside its budget. Return its summary.
---@param path string
---@return string
local function check_budget(path)
  local entries = "stream=width,height:format=duration,size"
  local probe = run({
    "ffprobe",
    "-v",
    "error",
    "-show_entries",
    entries,
    "-of",
    "json",
    path,
  }, "Budget")
  local data = vim.json.decode(probe)
  local width, height = data.streams[1].width, data.streams[1].height
  local bytes = assert(uv.fs_stat(path)).size
  local seconds = tonumber(data.format.duration)
  local summary = ("%s: %dx%d, %d bytes, %.1f s"):format(
    GIF.name,
    width,
    height,
    bytes,
    seconds
  )
  if width ~= GIF.width or height ~= GIF.height then
    reject(
      "Budget",
      ("%s; expected %dx%d"):format(summary, GIF.width, GIF.height)
    )
  end

  if bytes > GIF.bytes or seconds > GIF.seconds then
    reject("Budget", summary .. "; over its budget")
  end

  return summary
end

---Record the tape and run the gates. Return the GIF to publish.
---@param root string
---@param sha string
---@param family string the font family of the tape
---@return string
local function record(root, sha, family)
  local fontconfig = pin_font(root, family)
  local fixture = prepare(root, sha)
  require_clean_trees(root, "before the tape")
  check_project(root, fixture, true)
  local gif = render(root, fontconfig)
  require_clean_trees(root, "after the tape")
  check_project(root, fixture, false)
  check_statuses(read(vim.fs.joinpath(root, "status")))
  check_story(root)
  local text = clean(read(vim.fs.joinpath(root, "transcript")))
  local found =
    identifiers(text, uv.os_get_passwd().username, uv.os_gethostname())
  if #found > 0 then
    -- The message names the pattern only, never the account or the host.
    reject("Identifiers", ("the transcript holds %d of them"):format(#found))
  end

  print(check_budget(gif))
  return gif
end

---@param message string
local function usage(message)
  io.stderr:write(
    message,
    "\nusage: nvim -l doc/assets/demo/record.lua [--out DIR] [--rehearse]\n"
  )
  os.exit(2)
end

local function main()
  local out, rehearse = nil, false
  local index = 1
  while arg[index] do
    if
      arg[index] == "--enter"
      and arg[index + 2] == "--"
      and arg[index + 3]
    then
      return enter(arg[index + 1], vim.list_slice(arg, index + 3))
    elseif arg[index] == "--out" and arg[index + 1] then
      out = vim.fs.normalize(vim.fn.fnamemodify(arg[index + 1], ":p"))
      index = index + 1
    elseif arg[index] == "--rehearse" then
      rehearse = true
    else
      usage("unknown argument: " .. arg[index])
    end

    index = index + 1
  end

  if rehearse and not out then
    usage("--rehearse needs --out")
  end

  local tools = {
    "git",
    "nix",
    "unshare",
    "script",
    "bash",
    "fc-match",
    "vhs",
    "ffmpeg",
    "ffprobe",
  }
  for _, tool in ipairs(tools) do
    if vim.fn.executable(tool) ~= 1 then
      usage(tool .. " is not on PATH")
    end
  end

  -- The session hides /home and /tmp, so the work directory must be elsewhere.
  local root = assert(uv.fs_mkdtemp("/var/tmp/hangar-demo-XXXXXX"))
  local ok, result = xpcall(function()
    if not vim.startswith(uv.os_homedir(), "/home/") then
      error("the home must be under /home")
    end

    local copy = vim.fs.joinpath(root, "record.lua")
    assert(uv.fs_copyfile(vim.fs.joinpath(DEMO, "record.lua"), copy))
    local sha = source_commit(rehearse)
    local family = check_tape()
    local gif = record(root, sha, family)
    if not rehearse then
      assert(uv.fs_copyfile(gif, vim.fs.joinpath(ASSETS, GIF.name)))
    end

    return rehearse and ("Rehearsed commit %s; nothing published"):format(sha)
      or ("Recorded from commit %s. Inspect the frames before committing"):format(
        sha
      )
  end, function(failure)
    return type(failure) == "table" and failure.rejected
      or debug.traceback(failure)
  end)
  if out then
    assert(vim.fn.mkdir(out, "p") == 1)
    for name, kind in vim.fs.dir(root) do
      if kind == "file" then
        assert(
          uv.fs_copyfile(
            vim.fs.joinpath(root, name),
            vim.fs.joinpath(out, name)
          )
        )
      end
    end
  end

  vim.fn.delete(root, "rf")
  if not ok then
    io.stderr:write(result, "; nothing published\n")
    os.exit(1)
  end

  print(result)
end

main()
