require("vis")

-- Options

vis.events.subscribe(vis.events.INIT, function()
  -- the desktop's theme script writes the rime variant: rime, rime-frost, rime-glacier, ...
  local f = io.open(os.getenv("HOME") .. "/.local/state/rime/variant")
  local variant = f and f:read("l") or ""
  local theme = variant:match("^rime[%w-]*$") or "rime"
  if f then
    f:close()
  end
  vis:command("set theme " .. theme)
  vis:command("set ignorecase on")
  vis:command("set shell /bin/sh") -- the commands here are POSIX sh, not fish
end)

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
  vis:command("set relativenumbers on")
  vis:command("set tabwidth 2")
  vis:command("set expandtab " .. (win.syntax == "go" and "off" or "on")) -- gofmt indents with tabs
  vis:command("set autoindent on")
  vis:command("set colorcolumn 80")
end)

vis.ftdetect.filetypes.revo = { ext = { "%.rv$", "%.revo$" }, utility = { "^revo$" } }

-- Plugins

require("plugins/vis-treesitter")
require("plugins/vis-modal") -- status line
require("plugins/vis-autoclose")
require("plugins/vis-colorizer")
require("plugins/vis-gitsigns").display = "sign" -- "number", "bar", "background" or "sign"
require("plugins/vis-gitsigns").opacity = 0.1 -- 0 = invisible, 1 = solid like before
-- The cursor line's last commit after its end, on unless <leader>tb turned it off
local blame_state = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/vis/blame"
do
  local f = io.open(blame_state)
  require("plugins/vis-gitsigns").blame = not (f and f:read("l") == "off")
  if f then
    f:close()
  end
end
require("plugins/vis-indent-guides")
require("plugins/vis-cursor")
require("plugins/vis-smartindent")
local oil = require("plugins/vis-oil")
-- oil's folder (not its temp file), else just the file name
require("plugins/vis-modal").name = function(win)
  return oil.folder(win) or (win.file.name and win.file.name:match("[^/]*$"))
end
require("config/lsp") -- before the keys: it unmaps lspc's <Space>e
require("plugins/vis-semantic-tokens")
require("config/diagnostics")
require("plugins/vis-cmp").details = false -- after config/lsp, so its <C-space> replaces lspc's. Names only: K shows the rest
require("plugins/vis-peek") -- K: the definition under the cursor; after config/lsp, which unmaps lspc's K
require("config/format")

-- Keys: leader is <Space>, LSP keys are in config/lsp.lua

local normal, visual = vis.modes.NORMAL, vis.modes.VISUAL

-- System clipboard. Not "+y, which hangs vis 0.9 with wl-copy
vis:map(visual, " y", ":>vis-clipboard --copy >/dev/null 2>&1<Enter><Escape>", "Copy to the clipboard")
vis:map(normal, " p", '"+p', "Paste the clipboard")

vis:map(visual, "<Tab>", "<vis-operator-shift-right>gv", "Indent selection")
vis:map(visual, "<S-Tab>", "<vis-operator-shift-left>gv", "Dedent selection")

for _, mode in ipairs({ normal, visual, vis.modes.OPERATOR_PENDING }) do
  vis:map(mode, "S", "<vis-search-forward>", "Search forward")
end

local fd = "fd --type f -E node_modules -E bin -E obj </dev/null"

-- Opens the first path cmd prints, in a new window if this one is modified
local function open_from(cmd)
  local status, out = vis:pipe(cmd, false)
  vis:redraw()
  local path = status == 0 and out and out:match("[^\n]+")
  if not path then
    return false
  end
  vis:command((vis.win.file.modified and "open " or "e ") .. path:gsub("[\\\t \"']", "\\%1"))
  return true
end

local function find()
  open_from(fd .. " | vis-menu -b -i -p find")
end

vis:map(normal, " e", oil.open_parent, "Edit this file's folder (oil)")
vis:map(normal, "-", function() end, "Nothing") -- vis can't unmap its built-in - motion

vis:map(normal, " ff", find, "Find a file")

vis:map(normal, " tb", function()
  local gitsigns = require("plugins/vis-gitsigns")
  gitsigns.blame = not gitsigns.blame
  os.execute("mkdir -p '" .. blame_state:match("^(.*)/"):gsub("'", "'\\''") .. "'")
  local f = io.open(blame_state, "w")
  if f then
    f:write(gitsigns.blame and "on\n" or "off\n")
    f:close()
  end
  vis:info("blame " .. (gitsigns.blame and "on" or "off"))
end, "Toggle the cursor line's blame, remembered across sessions")

vis:command_register("find", function(argv)
  local query = table.concat(argv, " ")
  if query == "" then
    find()
  elseif not open_from(fd .. " | fzf --filter='" .. query:gsub("'", "'\\''") .. "' | head -n 1") then
    vis:info("No file matches " .. query)
  end
end, "Open a file: a menu, or the best match for the argument")
