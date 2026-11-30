-- Tests for extent.lua: lua test.lua
local dir = arg[0]:match("(.*/)") or "./"
local extent = dofile(dir .. "extent.lua")

local failed = 0
local function check(name, ok)
  if not ok then
    failed = failed + 1
    print("FAIL " .. name)
  end
end
local function lines(text)
  local t = {}
  for l in (text .. "\n"):gmatch("([^\n]*)\n") do
    t[#t + 1] = l
  end
  return function(i)
    return t[i]
  end
end

local lua = lines([[
-- Counts the words
-- in a file
local function words(path)
  local counts = {}

  for line in io.lines(path) do
    counts[line] = true
  end
  return counts
end
local x = 1
local y = 2]])
check("lua function, blank line inside", extent.extent(lua, 3, 2, 50) == 10)
check("one-line variable", extent.extent(lua, 11, 2, 50) == 11)
check("line inside a body", extent.extent(lua, 4, 2, 50) == 4)
check("docs above", extent.docs_above(lua, 3, 8) == 1)
check("no docs", extent.docs_above(lua, 11, 8) == 11)
check("max lines, a blank line only with more after", extent.extent(lua, 3, 2, 4) == 6)

local c = lines([[
#include <stdio.h>
struct Pixel {
  int x, y;
};

int area(int side,
         int scale)
{
  return side * side;
}
int z;]])
check("struct", extent.extent(c, 2, 2, 50) == 4)
check("brace on its own line, wrapped signature", extent.extent(c, 6, 2, 50) == 10)
check("#include isn't a comment", extent.docs_above(c, 2, 8) == 2)

local py = lines("def f(x):\n    return x\n\ny = f(1)")
check("python body, no closer", extent.extent(py, 1, 4, 50) == 2)

local meta = lines("---Inserts a value\n---@overload fun(t, v)\nfunction table.insert(t, pos, v) end\nlocal z")
check("past a doc annotation", extent.code_line(meta, 2, 10) == 3)
check("code line stays", extent.code_line(meta, 3, 10) == 3)
check("all comments stays", extent.code_line(lines("-- a\n-- b"), 1, 10) == 1)

local tabs = lines("func f() {\n\treturn\n}")
check("tab indent", extent.extent(tabs, 1, 8, 50) == 3)
check("expand", extent.expand("\tx\ty", 4) == "    x   y")

-- definition answers, lines as Lua 5.4's JSON decoder gives them: floats
local path, line, last = extent.location({ uri = "file:///a%20b.cpp", range = { start = { line = 1.0, character = 4.0 } } })
check("location", path == "/a b.cpp" and line == 2 and math.type(line) == "integer" and last == nil)
path, line, last = extent.location({ { targetUri = "file:///x.lua", targetSelectionRange = { start = { line = 9.0 } }, targetRange = { ["end"] = { line = 14.0 } } } })
check("location link", path == "/x.lua" and tostring(line) == "10" and last == 15)
check("no location", extent.location({}) == nil and extent.location(nil) == nil)

-- hover
check("hover string", extent.hover_text("plain") == "plain")
check("hover markup", extent.hover_text({ kind = "markdown", value = "**x**" }) == "**x**")
check("hover marked string", extent.hover_text({ language = "lua", value = "local x" }) == "```lua\nlocal x\n```")
check("hover list", extent.hover_text({ "a", { language = "c", value = "int x;" } }) == "a\n\n```c\nint x;\n```")
local md, code = extent.markdown("```lua\nlocal x = `y`\n```\n---\n\n\nsee `x` here", 40, 10)
check("markdown", table.concat(md, "|") == "local x = `y`||see x here" and code[1] == "lua" and code[3] == nil)
md = extent.markdown("one two three four", 9, 10)
check("markdown wraps", table.concat(md, "|") == "one two|three|four")
md = extent.markdown("### type-alias `auto`\n\n**double** here", 40, 10)
check("markdown marks", table.concat(md, "|") == "type-alias auto||double here")
md = extent.markdown("Represents a 32\\-bit signed integer\\.\n```c\nprintf(\"a\\n\");\n```", 60, 10)
check("markdown escapes, not in code", md[1] == "Represents a 32-bit signed integer." and md[2] == 'printf("a\\n");')
check("past the end", extent.extent(lua, 99, 2, 50) == 99)

if failed == 0 then
  print("ok")
end
os.exit(failed == 0 and 0 or 1)
