require("vis")

-- Options

vis.events.subscribe(vis.events.INIT, function()
  vis.ui.layout = vis.ui.layouts.VERTICAL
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

require("plugins/vis-ts-highlight")
require("plugins/vis-modal") -- status line
require("plugins/vis-autoclose")
require("plugins/vis-colorizer")

local plug = require("plugins/vis-plug")
plug.init({
  { "w0x7y/vis-gitsigns", alias = "gitsigns" },
  { "w0x7y/vis-indent-guides" },
  { "w0x7y/vis-cursorshape" },
  { "w0x7y/vis-smartindent" },
  { "w0x7y/vis-diredit", alias = "diredit" },
}, true)

local gitsigns = plug.plugins.gitsigns
gitsigns.display = "sign" -- "number", "bar", "background" or "sign"
gitsigns.opacity = 0.1 -- 0 = invisible, 1 = solid like before

-- A filled guide cell needs less contrast than a thin glyph.
vis.events.subscribe(vis.events.START, function()
  if vis.win.text_pos then
    return
  end
  local guides = package.loaded["plugins/vis-indent-guides"]
  local base = gitsigns.base
  local guide = guides and guides.style:match("fore:(#%x%x%x%x%x%x)")
  if not guide or not base or not base:match("^#%x%x%x%x%x%x$") then
    return
  end
  local shade = "#"
  for i = 2, 6, 2 do
    local bg = tonumber(base:sub(i, i + 1), 16)
    local fg = tonumber(guide:sub(i, i + 1), 16)
    shade = shade .. ("%02x"):format(math.floor(bg + (fg - bg) * 0.35 + 0.5))
  end
  guides.style = "back:" .. shade
end)

-- The cursor line's last commit after its end, on unless <leader>tb turned it off
local blame_state = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/vis/blame"
do
  local f = io.open(blame_state)
  gitsigns.blame = not (f and f:read("l") == "off")
  if f then
    f:close()
  end
end
local diredit = plug.plugins.diredit
-- diredit's folder (not its temp file), else just the file name
require("plugins/vis-modal").name = function(win)
  return diredit.folder(win) or (win.file.name and win.file.name:match("[^/]*$"))
end
require("config/lsp") -- before the keys: it unmaps lspc's <Space>e
require("plugins/vis-semantic-tokens")
require("config/diagnostics")
require("plugins/vis-cmp").details = false -- after config/lsp, so its <C-space> replaces lspc's. Names only: K shows the rest
require("plugins/vis-peek") -- K: the definition under the cursor; after config/lsp, which unmaps lspc's K
require("config/format")
-- :fzf [fzf arguments] picks a file: <Enter> opens it here, <C-s> or <C-v> in a split
require("plugins/vis-fzf-open").fzf_path = "FZF_DEFAULT_COMMAND='fd --type f -E node_modules -E bin -E obj' fzf"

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

vis:map(normal, " e", diredit.open_parent, "Edit this file's folder (diredit)")
vis:map(normal, "-", function() end, "Nothing") -- vis can't unmap its built-in - motion

vis:map(normal, " ff", ":fzf<Enter>", "Find a file")

vis:map(normal, " tb", function()
  gitsigns.blame = not gitsigns.blame
  os.execute("mkdir -p '" .. blame_state:match("^(.*)/"):gsub("'", "'\\''") .. "'")
  local f = io.open(blame_state, "w")
  if f then
    f:write(gitsigns.blame and "on\n" or "off\n")
    f:close()
  end
  vis:info("blame " .. (gitsigns.blame and "on" or "off"))
end, "Toggle the cursor line's blame, remembered across sessions")
