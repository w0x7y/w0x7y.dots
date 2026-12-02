require("vis")

local config = assert(os.getenv("VIS_TEST_CONFIG"))
local root = assert(os.getenv("VIS_TEST_ROOT"))
local managed = os.getenv("VIS_TEST_MANAGED") == "1"
local state = assert(os.getenv("XDG_STATE_HOME")) .. "/vis/blame"
local output = assert(io.open(root .. "/results", "w"))

local function report(line)
  output:write(line, "\n")
  output:flush()
end

local function read(path)
  local file = assert(io.open(path))
  local contents = file:read("*a")
  file:close()
  return contents
end

local function eq(actual, expected)
  assert(actual == expected, ("expected %q, got %q"):format(tostring(expected), tostring(actual)))
end

-- Record load order where it can affect highlighting, input or drawing.
local subscriptions = {}
local subscribe = vis.events.subscribe
vis.events.subscribe = function(event, handler, index)
  local source = debug.getinfo(handler, "S").source
  local name = source:match("/(plugins/[^/]+/.*)") or source:match("/(config/[^/]+%.lua)$")
  if name and not name:match("^plugins/vis%-plug/") then
    subscriptions[event] = subscriptions[event] or {}
    table.insert(subscriptions[event], index or #subscriptions[event] + 1, name)
  end
  return subscribe(event, handler, index)
end

-- Keep the desktop's selected theme and blame state untouched by the test.
local open = io.open
io.open = function(path, ...)
  if path == os.getenv("HOME") .. "/.local/state/rime/variant" then
    path = root .. "/variant"
  end
  return open(path, ...)
end

local loaded, startup_error = xpcall(dofile, debug.traceback, config .. "/visrc-under-test.lua")
vis.events.subscribe = subscribe
vis.events.subscribe(vis.events.START, function()
  io.open = open
  report(loaded and "READY" or ("FAIL startup\n" .. startup_error))
end)

local function lsp_diagnostics()
  local lspc = package.loaded["plugins/vis-lspc"]
  local entry = lspc and lspc.open_files[vis.win.file.path]
  for _, diagnostics in pairs(entry and entry.diagnostics or {}) do
    for _, diagnostic in ipairs(diagnostics) do
      if tostring(diagnostic.message):find("config_test_missing_global", 1, true) then
        return diagnostic
      end
    end
  end
end

local function check_config()
  local plugins = {
    "ts-highlight", "modal", "autoclose", "colorizer", "gitsigns", "indent-guides", "cursorshape",
    "smartindent", "diredit", "lspc", "semantic-tokens", "cmp", "peek", "format", "fzf-open",
  }
  for _, name in ipairs(plugins) do
    assert(package.loaded["plugins/vis-" .. name], name .. " did not load")
  end
  eq(package.loaded["plugins/vis-ts-highlight"].enabled, true)
  eq(package.loaded["plugins/vis-cmp"].details, false)
  eq(package.loaded["plugins/vis-format"].options.on_save, true)
  eq(package.loaded["plugins/vis-fzf-open"].fzf_path, "FZF_DEFAULT_COMMAND='fd --type f -E node_modules -E bin -E obj' fzf")
  report("ok plugins and native Tree-sitter module")

  assert(package.loaded["themes/rime-glacier"], "desktop theme was not applied")
  eq(vis.ui.layout, vis.ui.layouts.VERTICAL)
  eq(vis.options.ignorecase, true)
  eq(vis.options.shell, "/bin/sh")
  eq(vis.win.options.tabwidth, 2)
  eq(vis.win.options.expandtab, true)
  eq(vis.win.options.relativenumbers, true)
  eq(vis.win.options.colorcolumn, 80)
  report("ok theme and window options")

  local lspc = package.loaded["plugins/vis-lspc"]
  local server = lspc.get_running_ls(vis.win)
  assert(server and server.initialized, "Lua language server is not initialized")
  eq(lspc.highlight_diagnostics, "range")
  assert(lsp_diagnostics(), "Lua diagnostics were not received")
  report("ok real Lua language server and diagnostics")

  local gitsigns = package.loaded["plugins/vis-gitsigns"]
  eq(gitsigns.display, "sign")
  eq(gitsigns.opacity, 0.1)
  eq(gitsigns.blame, false)
  assert(type(gitsigns.blame_after) == "function", "diagnostics and blame spacing hook is missing")
  vis:feedkeys(" tb")
  eq(gitsigns.blame, true)
  eq(read(state), "on\n")
  vis:feedkeys(" tb")
  eq(gitsigns.blame, false)
  eq(read(state), "off\n")
  report("ok git signs, diagnostics spacing and persisted blame toggle")

  assert(vis:command("open indent.lua"))
  vis:feedkeys("i(<Escape>")
  eq(vis.win.file.lines[1], "()")
  vis.win.file:delete(0, 2)
  vis.win.selection.pos = 0
  vis:feedkeys("iif true then<Enter>print(1)<Enter>end<Escape>")
  eq(vis.win.file.lines[1], "if true then")
  eq(vis.win.file.lines[2], "  print(1)")
  eq(vis.win.file.lines[3], "end")
  report("ok smart indent, dedent and bracket autoclose")

  assert(vis:command("open format.lua"))
  vis:feedkeys("A -- formatted<Escape>:w<Enter>")
  eq(read(root .. "/files/format.lua"), "local n = { 1, 2 } -- formatted\n")
  report("ok format on save with StyLua")

  vis:feedkeys(" e")
  local diredit = package.loaded["plugins/vis-diredit"]
  eq(diredit.folder(vis.win), root .. "/files/")
  eq(package.loaded["plugins/vis-modal"].name(vis.win), root .. "/files/")
  report("ok directory navigation and status line")

  for _, event in ipairs({ "INPUT", "WIN_HIGHLIGHT", "UI_DRAW", "FILE_SAVE_PRE" }) do
    local registered = assert(subscriptions[vis.events[event]])
    report(event .. " " .. table.concat(registered, " "))
  end

  if managed then
    assert(package.loaded["plugins/vis-plug"], "vis-plug was not loaded")
    for _, name in ipairs({ "gitsigns", "indent-guides", "cursorshape", "smartindent", "diredit" }) do
      local path = assert(package.searchpath("plugins/vis-" .. name, package.path))
      eq(path, os.getenv("VIS_PLUG_HOME") .. "/plugins/vis-" .. name .. "/init.lua")
    end
    assert(vis:command("plug-list"))
    local listing = vis.win.file:content(0, vis.win.file.size)
    for _, name in ipairs({ "gitsigns", "indent-guides", "cursorshape", "smartindent", "diredit" }) do
      assert(listing:find("w0x7y/vis-" .. name, 1, true), name .. " is missing from :plug-list")
    end
    report("ok five plugins loaded from vis-plug and listed by :plug-list")
  end
end

vis:command_register("config-test", function()
  if not lsp_diagnostics() then
    return true
  end
  local ok, err = xpcall(check_config, debug.traceback)
  report(ok and "PASS" or ("FAIL\n" .. err))
  output:close()
  vis:command("qall!")
  return true
end)
