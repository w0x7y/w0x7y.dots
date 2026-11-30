-- Diagnostics on the status line: the cursor line's problem and the file's totals
local lspc = require("plugins/vis-lspc")
local modal = require("plugins/vis-modal")
local style_compat = require("plugins/style-compat")

local M = {}

-- Indexed by LSP severity
local NAMES = { "error", "warning", "info", "hint" }
local LETTERS = { "E", "W", "I", "H" }

-- message: the cursor line's problem, count: a total, gap: between totals.
-- vis-modal draws them as pills, whose caps take the back: color beside them
M.styles = {
  message = { "fore:red", "fore:yellow", "fore:blue", "fore:cyan" },
  count = { "fore:red", "fore:yellow", "fore:blue", "fore:cyan" },
  gap = "",
}

-- A file's diagnostics from all its servers
local function diagnostics(file)
  local open = file and file.path and lspc.open_files[file.path]
  local all = {}
  for _, list in pairs(open and open.diagnostics or {}) do
    for _, diagnostic in ipairs(list) do
      all[#all + 1] = diagnostic
    end
  end
  return all
end

local function severity(diagnostic)
  local s = diagnostic.severity
  return NAMES[s] and s or 1 -- lspc treats a missing severity as an error too
end

-- vis lines start at 1, LSP lines at 0. A range ending at column 0 stops before that line
local function covers(diagnostic, line)
  local first, last = diagnostic.range.start, diagnostic.range["end"]
  local stop = (last.character == 0 and last.line > first.line) and last.line - 1 or last.line
  return first.line <= line - 1 and line - 1 <= stop
end

-- More severe first, then further left
local function worse(a, b)
  local sa, sb = severity(a), severity(b)
  return sa < sb or (sa == sb and a.range.start.character < b.range.start.character)
end

-- The worst problem on a line and how many others it has
local function at_line(file, line)
  local worst, count = nil, 0
  for _, diagnostic in ipairs(diagnostics(file)) do
    if covers(diagnostic, line) then
      count = count + 1
      if not worst or worse(diagnostic, worst) then
        worst = diagnostic
      end
    end
  end
  return worst, count - 1
end

local function counts(file)
  local n = { 0, 0, 0, 0 }
  for _, diagnostic in ipairs(diagnostics(file)) do
    local s = severity(diagnostic)
    n[s] = n[s] + 1
  end
  return n
end

-- Normal mode only, like the blame: hidden in insert, replace and visual mode.
-- Operator-pending counts as normal, or dw would flicker, and a : or / prompt keeps
-- them: it's insert mode in a window vis:windows() skips
local function shown()
  if vis.mode == vis.modes.NORMAL or vis.mode == vis.modes.OPERATOR_PENDING then
    return true
  end
  for win in vis:windows() do
    if win == vis.win then
      return false
    end
  end
  return true
end

-- The text the servers last got, including lspc's own sends
vis.events.subscribe(lspc.events.LS_DID_OPEN, function(_, file)
  lspc.open_files[file.path].sent = file:content(0, file.size)
end)
vis.events.subscribe(lspc.events.LS_INITIALIZED, function(ls)
  local send = ls.send_did_change
  function ls:send_did_change(file)
    send(self, file)
    lspc.open_files[file.path].sent = file:content(0, file.size)
  end
end)

-- vis has no mode or change event, so check each redraw. Index 1: before lspc draws
local showing, highlight = true, nil
vis.events.subscribe(vis.events.WIN_HIGHLIGHT, function(win)
  if shown() ~= showing then
    showing = not showing
    if showing then
      lspc.highlight_diagnostics = highlight
    else
      highlight, lspc.highlight_diagnostics = lspc.highlight_diagnostics, nil
    end
  end
  local file = win.file
  local open = showing and win == vis.win and file.path and lspc.open_files[file.path]
  -- shortcut: copies the buffer each redraw, use a change event if vis adds one
  if not open or file:content(0, file.size) == open.sent then
    return
  end
  for ls in pairs(open.language_servers) do
    ls:send_did_change(file)
    ls:request_diagnostics(win)
  end
end, 1)

-- Each line's worst problem after its end, like nvim's diagnostic virtual text, as a
-- pill. Draws with win:text_pos, from vis-gitsigns' patches/text_pos.patch
local CAP_LEFT, CAP_RIGHT = "\u{e0b6}", "\u{e0b4}"
local GAP = 2 -- cells between a line's end and its pill: where the newline shows, and a space
local STYLE = style_compat.id(60)

-- A line's width in cells, tabs to the next stop, to follow wrapped lines
local function width(line, tabwidth)
  local col = 0
  for char in line:gmatch("[%z\1-\127\192-\255][\128-\191]*") do
    col = char == "\t" and col + tabwidth - col % tabwidth or col + 1
  end
  return col
end

-- Each line's worst problem, on the line it starts
local function worst_by_line(file)
  local by = {}
  for _, diagnostic in ipairs(diagnostics(file)) do
    local line = diagnostic.range.start.line + 1
    if not by[line] or worse(diagnostic, by[line]) then
      by[line] = diagnostic
    end
  end
  return by
end

-- A problem's pill as { text, style } parts, cut with … to fit room cells, and its width
local function pill(diagnostic, room)
  local style = M.styles.message[severity(diagnostic)]
  local tint = style:match("back:(#%x+)") -- the caps, where the theme gives the pill a background
  local caps = tint and 2 or 0
  local text = tostring(diagnostic.message):gsub("%s*\n%s*", " ")
  local cells = utf8.len(text) or #text
  if room - caps < 6 then
    return nil, 0
  elseif cells > room - caps then
    text = text:sub(1, utf8.offset(text, room - caps) - 1) .. "…"
    cells = room - caps
  end
  if not tint then
    return { { text, style } }, cells
  end
  local cap = "fore:" .. tint
  return { { CAP_LEFT, cap }, { text, style }, { CAP_RIGHT, cap } }, cells + caps
end

-- A line's end on screen: its last row's column, in a view vw wide
local function line_end(line, tabwidth, vw)
  local cells = width(line, tabwidth)
  return math.floor(cells / vw), cells % vw
end

vis.events.subscribe(vis.events.UI_DRAW, function()
  if not shown() then
    return
  end
  for win in vis:windows() do
    local viewport = win.viewport
    local vw = viewport.width
    if win.text_pos and vw > 0 then
      local by = worst_by_line(win.file)
      local lines, tabwidth = win.file.lines, win.options.tabwidth or 8
      local sidebar = win.width - vw
      local row = 0
      for n = viewport.lines.start, viewport.lines.finish do
        if row >= viewport.height then
          break
        end
        local text = lines[n] or ""
        local down, col = line_end(text, tabwidth, vw)
        if by[n] then
          local x = col + GAP
          for _, part in ipairs(pill(by[n], vw - x) or {}) do
            style_compat.define(win, STYLE, part[2])
            win:text_pos(STYLE, sidebar + x, row + down, part[1])
            x = x + utf8.len(part[1])
          end
        end
        row = row + down + 1
      end
    end
  end
end)

-- vis-gitsigns' blame goes after the pill
local gitsigns = package.loaded["plugins/vis-gitsigns"]
if gitsigns then
  gitsigns.blame_after = function(win, line)
    local diagnostic = shown() and worst_by_line(win.file)[line]
    if not diagnostic then
      return 0
    end
    local vw = win.viewport.width
    local _, col = line_end(win.file.lines[line] or "", win.options.tabwidth or 8, vw)
    local _, cells = pill(diagnostic, vw - col - GAP)
    return GAP + cells
  end
end

-- A pill after the file name, focused window only
table.insert(modal.left, function(win)
  if win ~= vis.win or not shown() then
    return
  end
  local diagnostic, others = at_line(win.file, win.selection.line)
  if not diagnostic then
    return
  end
  local s = severity(diagnostic)
  local message = tostring(diagnostic.message):gsub("%s*\n%s*", " ")
  local text = NAMES[s] .. ": " .. message .. (others > 0 and " (+" .. others .. ")" or "")
  return { { text, M.styles.message[s] } }
end)

-- A pill before line:col: E1 W2, plain without focus
table.insert(modal.right, function(win)
  if not shown() then
    return
  end
  local focused = win == vis.win
  local n = counts(win.file)
  local parts = {}
  for s = 1, 4 do
    if n[s] > 0 then
      if #parts > 0 then
        parts[#parts + 1] = { " ", focused and M.styles.gap or nil }
      end
      parts[#parts + 1] = { LETTERS[s] .. n[s], focused and M.styles.count[s] or nil }
    end
  end
  return parts
end)

return M
