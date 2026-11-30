-- Tests for fuzzy.lua: lua test.lua
local dir = arg[0]:match("(.*/)") or "./"
local fuzzy = dofile(dir .. "fuzzy.lua")

local failed = 0
local function check(name, ok)
  if not ok then
    failed = failed + 1
    print("FAIL " .. name)
  end
end
local function same(a, b)
  return table.concat(a, ",") == table.concat(b, ",")
end

-- matching
check("no match", fuzzy.match("xyz", "print") == nil)
check("letters out of order", fuzzy.match("tp", "print") == nil)
local _, pos = fuzzy.match("pt", "print")
check("positions", same(pos, { 1, 5 }))
check("smartcase", fuzzy.match("Pr", "print") == nil and fuzzy.match("pr", "Print") ~= nil)
check("empty query", fuzzy.match("", "anything") == 0)
local function better(q, a, b)
  return fuzzy.match(q, a) > fuzzy.match(q, b)
end
check("prefix beats middle", better("str", "string", "tostring"))
check("word start beats gap", better("gs", "get_size", "glass"))
check("camelCase hump", better("gs", "getSize", "gloss"))
check("length doesn't score", fuzzy.match("fmt", "fmt") == fuzzy.match("fmt", "fmtlong"))

-- sorting
local items = {
  { label = "b", score = 5, rank = 3, sort = "b" },
  { label = "a", score = 5, rank = 1, sort = "z" },
  { label = "c", score = 9, rank = 3, sort = "c" },
}
fuzzy.sort(items)
check("sort", items[1].label == "c" and items[2].label == "a" and items[3].label == "b")
items = { { label = "abcd", score = 1, rank = 1, sort = "x" }, { label = "ab", score = 1, rank = 1, sort = "x" } }
check("shorter breaks a tie", fuzzy.sort(items)[1].label == "ab")

-- snippets
local text, cursor = fuzzy.plain_snippet("print($1)")
check("empty stop", text == "print()" and cursor == 6)
text, cursor = fuzzy.plain_snippet("for ${1:i} = 1, ${2:n} do\n\t$0\nend")
check("placeholders", text == "for i = 1, n do\n\t\nend" and cursor == #"for i = 1, n do\n\t")
text = fuzzy.plain_snippet("f(${1:g(${2:x})})")
check("nested", text == "f(g(x))")
text = fuzzy.plain_snippet("${1|a,b|}")
check("choice", text == "a")
text, cursor = fuzzy.plain_snippet("plain")
check("no stops", text == "plain" and cursor == nil)
text, cursor = fuzzy.plain_snippet("f($2, $1)")
check("first stop by number", text == "f(, )" and cursor == 4)

-- docs
local lines = fuzzy.doc_lines({ kind = "markdown", value = "```lua\nf(x)\n```\none two three four" }, 9, 10)
check("fences and wrap", same(lines, { "f(x)", "one two", "three", "four" }))
check("max lines", #fuzzy.doc_lines("a\nb\nc\nd", 10, 2) == 2)
local code
lines, code = fuzzy.doc_lines("```lua\nlocal x = `y`\n```\n---\n\n\nsee `x`", 40, 10)
check("code kept, rule and blanks folded", same(lines, { "local x = `y`", "", "see x" }))
check("code marked with its language", code[1] == "lua" and code[3] == nil)

if failed == 0 then
  print("ok")
end
os.exit(failed == 0 and 0 or 1)
