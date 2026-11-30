-- vis-smartindent: smart indentation in insert mode. <Enter> keeps the line's indent,
-- adds a level after a line that opens a block and splits {|} over three lines. Typing
-- a line's closing bracket or word (end, else, fi, ...) dedents it under its block's opener
local M = {}

-- Patterns for a line, up to the cursor, that opens a block. Brackets open one everywhere
-- shortcut: a trailing comment hides the opener, strip comments per language if that bites
M.opens = {
  lua = { "%f[%w]then$", "%f[%w]do$", "%f[%w]else$", "%f[%w]repeat$", "%f[%w]function%f[%W][^()]*%b()$" },
  bash = { "%f[%w]then$", "%f[%w]do$", "%f[%w]else$", "%f[%w]in$" },
  ruby = { "%f[%w]do$", "%f[%w]then$", "%f[%w]else$", "|[^|]*|$" },
  elixir = { "%f[%w]do$", "%f[%w]else$", "%->$" },
  revo = { "%f[%w]do$", "%f[%w]else$" },
  python = { ":$" },
  yaml = { ":$" },
}

-- Whole lines (trimmed) that close or continue a block
M.closes = {
  lua = { "^end$", "^else$", "^elseif$", "^until$" },
  bash = { "^fi$", "^done$", "^esac$", "^else$", "^elif$" },
  ruby = { "^end$", "^else$", "^elsif$" },
  elixir = { "^end$", "^else$" },
  revo = { "^end$", "^else$" },
  python = { "^else$", "^elif$", "^except$", "^finally$" },
}

local close_of = { ["{"] = "}", ["("] = ")", ["["] = "]" }

local function matches(patterns, text)
  for _, pattern in ipairs(patterns or {}) do
    if text:find(pattern) then
      return true
    end
  end
  return false
end

local function opens(syntax, text)
  text = text:match("^(.-)%s*$")
  return close_of[text:sub(-1)] ~= nil or matches(M.opens[syntax], text)
end

local function closes(syntax, text)
  text = text:match("^%s*(.-)%s*$")
  return text:find("^[%]})]$") ~= nil or matches(M.closes[syntax], text)
end

local function unit(win)
  return win.options.expandtab and string.rep(" ", win.options.tabwidth) or "\t"
end

-- Byte position where pos's line starts. vis 0.9 has no file:pos_by_linecol
local function line_start(file, pos)
  local stop = pos
  while stop > 0 do
    local from = math.max(0, stop - 1024)
    local newline = file:content(from, stop - from):match(".*()\n")
    if newline then
      return from + newline
    end
    stop = from
  end
  return 0
end

-- Text on the selection's line before the cursor
local function before_cursor(file, sel)
  local start = line_start(file, sel.pos)
  return file:content(start, sel.pos - start)
end

-- <Enter>'s newline, exported for plugins that take the key over, like vis-cmp
function M.newline()
  local win = vis.win
  local file, u = win.file, unit(win)
  for sel in win:selections_iterator() do
    local before = before_cursor(file, sel)
    local indent = before:match("^[ \t]*")
    local text, offset = "\n" .. indent, nil
    if opens(win.syntax, before) then
      text = text .. u
      local after = file:content(sel.pos, 1)
      if after ~= "" and after == close_of[before:match("(.)%s*$")] then
        offset = #text -- the cursor stays on the new middle line
        text = text .. "\n" .. indent
      end
    end
    local pos = sel.pos
    file:insert(pos, text)
    sel.pos = pos + (offset or #text)
  end
end
vis:map(vis.modes.INSERT, "<Enter>", M.newline, "Newline, indented for the block it opens")

-- Sets the indent of the line starting at start to its block opener's: the previous
-- non-blank line's, one level less unless that line opens the block. Only ever dedents.
-- Returns how many bytes it removed
local function dedent(win, line, start)
  local file, u = win.file, unit(win)
  local prev = line - 1
  while prev > 0 and not file.lines[prev]:find("%S") do
    prev = prev - 1
  end
  if prev == 0 then
    return 0
  end
  local target = file.lines[prev]:match("^[ \t]*")
  if not opens(win.syntax, file.lines[prev]) and target:sub(-#u) == u then
    target = target:sub(1, -#u - 1)
  end
  local current = file.lines[line]:match("^[ \t]*")
  if #current <= #target then
    return 0
  end
  file:delete(start, #current)
  file:insert(start, target)
  return #current - #target
end

-- Index 1 runs this before vis-autoclose, whose handler stops the others
vis.events.subscribe(vis.events.INPUT, function(key)
  local win = vis.win
  local sel = win.selection
  local file = win.file
  local before = before_cursor(file, sel)
  local rest = (file.lines[sel.line] or ""):sub(#before + 1)
  -- shortcut: `end` dedents as typed, so a line starting `ending` ends up dedented like vim's
  if rest:find("%S") or not closes(win.syntax, before .. key) then
    return nil
  end
  for s in win:selections_iterator() do
    local pos, start = s.pos, line_start(file, s.pos)
    local text = file:content(start, pos - start) .. key
    file:insert(pos, key)
    -- the cursor goes last: editing the line before it can lose its mark
    local removed = closes(win.syntax, text) and dedent(win, s.line, start) or 0
    s.pos = pos + #key - removed
  end
  return true
end, 1)

return M
