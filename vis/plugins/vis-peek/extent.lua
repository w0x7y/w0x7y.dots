-- vis-peek's text helpers, no vis needed: `lua test.lua` runs their tests.
-- line(i) gives a file's line i, or nil past its end
local M = {}

-- Cells of a line's leading whitespace, tabs to the next stop
local function indent(text, tabwidth)
  local col = 0
  for char in text:match("^[ \t]*"):gmatch(".") do
    col = char == "\t" and col + tabwidth - col % tabwidth or col + 1
  end
  return col
end

local function closes(text)
  return text:find("^%s*[%]})]") ~= nil or text:find("^%s*end%f[%W]") ~= nil
end

-- The last line of the definition starting at line n: the lines indented deeper (a
-- wrapped signature, a body), the { of a brace on its own line, and a closing }, end or )
-- back at its indent. A one-line definition ends where it starts. Stops after max lines
function M.extent(line, n, tabwidth, max)
  local first = line(n)
  if not first then
    return n
  end
  local base = indent(first, tabwidth)
  local opened = first:find("{%s*$") ~= nil -- else a lone { at its indent opens the body
  local last, i = n, n + 1
  while i - n < max do
    local text = line(i)
    if not text then
      break
    elseif not text:find("%S") then
      i = i + 1 -- a blank line counts only if more of the body follows
    elseif indent(text, tabwidth) > base then
      last, i = i, i + 1
    elseif not opened and text:find("^%s*{%s*$") then
      opened, last, i = true, i, i + 1
    else
      if closes(text) then
        last = i
      end
      break
    end
  end
  return last
end

-- A comment line: --, //, /*, *, or # and a space (not #include)
function M.comment(text)
  return text ~= nil and (text:find("^%s*%-%-") or text:find("^%s*//") or text:find("^%s*/?%*") or text:find("^%s*#%s")) ~= nil
end

-- The code line a definition at line n is about: n, or past the comment it's on (servers
-- can point at a doc annotation above the code), at most max lines down
function M.code_line(line, n, max)
  local i = n
  while M.comment(line(i)) and line(i + 1) and i - n < max do
    i = i + 1
  end
  return M.comment(line(i)) and n or i
end

-- The first line of the comment right above line n, its docs, or n when there is none.
-- Looks at most max lines up
function M.docs_above(line, n, max)
  local first = n
  for i = n - 1, math.max(1, n - max), -1 do
    if M.comment(line(i)) then
      first = i
    else
      break
    end
  end
  return first
end

-- A file:// URI's path
function M.uri_to_path(uri)
  return (uri:gsub("^file://", ""):gsub("%%(%x%x)", function(h)
    return string.char(tonumber(h, 16))
  end))
end

-- The first location of a definition answer (a Location, or a list of Locations or
-- LocationLinks): its file, the name's line, and the line its full range ends on when the
-- server gives one (a LocationLink's targetRange). Lines count from 1, and are integers
-- even when the JSON decoder made them floats (Lua 5.4's does)
function M.location(result)
  local loc = type(result) == "table" and (result.uri or result.targetUri) and result or (type(result) == "table" and result[1])
  if type(loc) ~= "table" then
    return nil
  end
  local uri = loc.uri or loc.targetUri
  local name = loc.range or loc.targetSelectionRange or loc.targetRange
  if not uri or not name then
    return nil
  end
  local full = loc.targetRange
  return M.uri_to_path(uri), math.floor(name.start.line) + 1, full and math.floor(full["end"].line) + 1
end

-- A line with tabs expanded to spaces, for a popup that gives each character a cell
function M.expand(text, tabwidth)
  local out, col = {}, 0
  for char in text:gmatch(utf8.charpattern) do
    if char == "\t" then
      local n = tabwidth - col % tabwidth
      out[#out + 1] = string.rep(" ", n)
      col = col + n
    else
      out[#out + 1] = char
      col = col + 1
    end
  end
  return table.concat(out)
end

return M
