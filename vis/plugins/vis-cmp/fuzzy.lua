-- vis-cmp's matching and text helpers, no vis needed: `lua test.lua` runs their tests
local M = {}

-- How well query matches label, and the byte positions of its letters there, or nil when
-- the letters aren't all in the label in order. Case-insensitive unless the query has an
-- upper-case letter. A match at the start, after a _, . or - or at a camelCase hump, or
-- right after the last one scores up and gaps score down, like fzf. Length isn't part of
-- the score: the server's own order (sortText) knows better, so it only breaks ties
function M.match(query, label)
  if query == "" then
    return 0, {}
  end
  local smart = query:find("%u") ~= nil
  local q = smart and query or query:lower()
  local l = smart and label or label:lower()
  local positions, score, qi, prev = {}, 0, 1, 0
  for li = 1, #l do
    if qi > #q then
      break
    end
    if l:sub(li, li) == q:sub(qi, qi) then
      local bonus = 1
      if li == 1 then
        bonus = bonus + 8
      elseif prev == li - 1 then
        bonus = bonus + 5
      else
        local before, char = label:sub(li - 1, li - 1), label:sub(li, li)
        if not before:find("%w") or (char:find("%u") and not before:find("%u")) then
          bonus = bonus + 4
        end
        score = score - math.min(li - prev - 1, 3)
      end
      score = score + bonus
      positions[#positions + 1] = li
      prev = li
      qi = qi + 1
    end
  end
  if qi <= #q then
    return nil
  end
  if label:sub(1, #query) == query then
    score = score + 10
  end
  return score, positions
end

-- Best match first, then by source (lsp before path before buffer), the server's own
-- order (sortText), the shorter label and the label
function M.sort(items)
  table.sort(items, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    elseif a.rank ~= b.rank then
      return a.rank < b.rank
    elseif a.sort ~= b.sort then
      return a.sort < b.sort
    elseif #a.label ~= #b.label then
      return #a.label < #b.label
    end
    return a.label < b.label
  end)
  return items
end

-- An LSP snippet as plain text, for a vis without a snippet engine: ${1:name} keeps its
-- name, ${1|a,b|} its first choice, and $1, ${2} and $0 go. Also returns where the
-- cursor belongs: the first empty tab stop, like the ( of `f($1)`, or nil for the end
function M.plain_snippet(snippet)
  local text = snippet
  repeat -- innermost placeholders first, so ${1:f(${2:x})} becomes f(x)
    local before = text
    text = text:gsub("%${%d+:([^{}]*)}", "%1")
  until text == before
  text = text:gsub("%${%d+|([^,|}]*)[^}]*|}", "%1")
  local cursor
  local marked = text:gsub("%${(%d+)}", "$%1")
  local first = math.huge
  for digits in marked:gmatch("%$(%d+)") do
    local stop = tonumber(digits)
    if stop > 0 and stop < first then
      first = stop
    end
  end
  if first == math.huge and marked:find("%$0") then
    first = 0
  end
  if first ~= math.huge then
    local at = marked:find("%$" .. first .. "%f[%D]")
    cursor = #(marked:sub(1, at - 1):gsub("%$%d+", ""):gsub("\\([%$}\\])", "%1"))
  end
  text = marked:gsub("%$%d+", ""):gsub("\\([%$}\\])", "%1")
  return text, cursor
end

-- A documentation value (a string or { kind, value } markup) as lines of at most width
-- cells, for a plain panel: rules become a blank line, blank runs one, and backticks
-- outside code go. The second result marks the lines of fenced code with their language
-- (the fence's, or true)
function M.doc_lines(doc, width, max)
  local text = type(doc) == "table" and doc.value or doc or ""
  local out, code = {}, {}
  local fence, blank = nil, true
  local function add(line)
    out[#out + 1] = line
    code[#out] = fence
  end
  for source in (text .. "\n"):gmatch("([^\n]*)\n") do
    local opens = source:match("^%s*```(%S*)")
    if opens then
      fence = not fence and (opens ~= "" and opens or true) or nil
    else
      local line = source:gsub("%s+$", "")
      if not fence then
        line = line:find("^%s*[-*_][-*_][-*_]+$") and "" or line:gsub("`", "")
      end
      if line == "" then
        if not blank then
          add("")
          blank = true
        end
      else
        blank = false
        repeat
          local cut = line
          if utf8.len(line) and utf8.len(line) > width then
            local limit = utf8.offset(line, width + 1) - 1
            local space = line:sub(1, limit):find("%s[^%s]*$")
            cut = line:sub(1, space and space > 1 and space - 1 or limit)
          end
          add(cut)
          line = line:sub(#cut + 1):gsub("^%s+", "")
        until line == "" or #out >= max
      end
    end
    if #out >= max then
      break
    end
  end
  while out[#out] == "" do
    out[#out] = nil
  end
  return out, code
end

return M
