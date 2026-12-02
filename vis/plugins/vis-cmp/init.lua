-- vis-cmp: a completion menu for vis, like blink.cmp. As you type it fuzzy-matches the
-- language server's completions (through vis-lspc), paths and the buffer's words, and
-- draws them under the cursor, each kind in its theme color and the matched letters lit.
-- <Tab>/<S-Tab> pick, <Enter> accepts what you picked, <C-y> accepts the first, <C-e>
-- closes, <C-space> opens it or shows the picked item's docs. It draws with win:text_pos,
-- from vis-gitsigns' patch. On stock vis, <C-space> opens fzf or vis-menu.
local source_dir = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"
local fuzzy = dofile(source_dir .. "fuzzy.lua")
local ui = vis.ui

local M = {}

M.max_items = 10 -- rows shown at once; the list scrolls past them
M.max_label = 40 -- label cells; longer labels are cut with …
M.min_chars = 1 -- letters typed before the menu opens on its own
M.buffer_min = 3 -- shortest buffer word offered
M.max_size = 512 * 1024 -- no buffer words from bigger files
M.doc_width = 60 -- the docs panel's size
M.doc_height = 14
M.docs = false -- the docs panel opens with the menu; <C-space> toggles it
-- Parts to turn off
M.auto = true -- opens as you type; false: only <C-space> opens it
M.sources = { lsp = true, path = true, buffer = true }
M.details = true -- signatures after names and the docs' detail line; false: bare names, each once
M.kinds = true -- the kind column
M.match = true -- the matched letters lit
M.doc_code = true -- the docs' code highlighted by vis's lexer
-- Styles, each overriding the theme: menu, selected (backgrounds), text, match, extra,
-- detail, and one per kind name (Function, Variable, ...)
M.styles = {}

local KINDS = {
  "Text", "Method", "Function", "Constructor", "Field", "Variable", "Class", "Interface", "Module",
  "Property", "Unit", "Value", "Enum", "Keyword", "Snippet", "Color", "File", "Reference",
  "Folder", "EnumMember", "Constant", "Struct", "Event", "Operator", "TypeParameter",
}
local SNIPPET, FILE, FOLDER = 15, 17, 19
-- Each kind's theme style, as rime colors blink.cmp's kinds
local KIND_STYLE = {
  Text = "STYLE_DEFAULT", Method = "STYLE_FUNCTION", Function = "STYLE_FUNCTION",
  Constructor = "STYLE_CONSTRUCTOR", Field = "STYLE_PROPERTY", Variable = "STYLE_VARIABLE",
  Class = "STYLE_TYPE", Interface = "STYLE_TYPE", Module = "STYLE_MODULE", Property = "STYLE_PROPERTY",
  Unit = "STYLE_NUMBER", Value = "STYLE_NUMBER", Enum = "STYLE_TYPE", Keyword = "STYLE_KEYWORD",
  Snippet = "STYLE_STRING", Color = "STYLE_NUMBER", File = "STYLE_DEFAULT", Reference = "STYLE_CONSTANT_BUILTIN",
  Folder = "STYLE_FUNCTION", EnumMember = "STYLE_CONSTANT", Constant = "STYLE_CONSTANT", Struct = "STYLE_TYPE",
  Event = "STYLE_KEYWORD", Operator = "STYLE_OPERATOR", TypeParameter = "STYLE_TYPE",
}

local STYLE = ui.style_push and ui:style_push() or 59

local function define_style(win, spec)
  if ui.style_define then
    return ui:style_define(STYLE, spec)
  end
  return win:style_define(STYLE, spec)
end

-- One attribute of a theme style, like "fore" of STYLE_FUNCTION
local function theme(key, attr)
  local spec = vis.lexers[key]
  return type(spec) == "string" and spec:match(attr .. ":([^,]+)") or nil
end

-- The styles for this draw: the menu takes the cursor line's background, the picked row
-- the selection's, matched letters the function color in bold
local function palette()
  local s = M.styles
  local p = {
    menu = s.menu or ("back:" .. (theme("STYLE_CURSOR_LINE", "back") or theme("STYLE_SELECTION", "back") or "black")),
    selected = s.selected or ("back:" .. (theme("STYLE_SELECTION", "back") or "blue") .. ",bold"),
    text = s.text or ("fore:" .. (theme("STYLE_DEFAULT", "fore") or "white")),
    match = s.match or ("fore:" .. (theme("STYLE_FUNCTION", "fore") or "blue") .. ",bold"),
    extra = s.extra or ("fore:" .. (theme("STYLE_COMMENT", "fore") or "white")),
    detail = s.detail or ("fore:" .. (theme("STYLE_COMMENT", "fore") or "white") .. ",italics"),
    kind = {},
  }
  for _, name in ipairs(KINDS) do
    local fore = theme(KIND_STYLE[name], "fore")
    p.kind[name] = s[name] or (fore and "fore:" .. fore or p.text)
  end
  return p
end

local function put(win, x, y, text, spec)
  define_style(win, spec)
  win:text_pos(STYLE, x, y, text)
end

-- Cells a text takes, tabs to the next stop
local function cells(text, tabwidth)
  local col = 0
  for char in text:gmatch(utf8.charpattern) do
    col = char == "\t" and col + tabwidth - col % tabwidth or col + 1
  end
  return col
end

local function len(text)
  return utf8.len(text) or #text
end

-- The line before pos, byte-exact (selection.col counts characters)
local function text_before(file, pos)
  local from = math.max(0, pos - 4096)
  return file:content(from, pos - from):match("[^\n]*$")
end

local function find_module(suffix)
  for name, mod in pairs(package.loaded) do
    if type(mod) == "table" and name:sub(-#suffix) == suffix then
      return mod
    end
  end
end

-- Language servers -----------------------------------------------------------

local function path_to_uri(path)
  return "file://" .. path:gsub("[^%w/%-%._~]", function(c)
    return string.format("%%%02X", c:byte())
  end)
end

-- vis-lspc's servers for a file that complete, initialized
local function servers(file)
  local lspc = find_module("vis-lspc")
  local open = lspc and lspc.open_files and file.path and lspc.open_files[file.path]
  local list = {}
  for ls in pairs(open and open.language_servers or {}) do
    if ls.initialized and ls.capabilities and ls.capabilities.completionProvider then
      list[#list + 1] = ls
    end
  end
  return list
end

-- Answers to our requests come to handler(result) instead of vis-lspc's own handling
local function hook(ls)
  if ls.vis_cmp_hooked then
    return
  end
  ls.vis_cmp_hooked = true
  local handle = ls.handle_method_response
  function ls:handle_method_response(response, req)
    local ctx = req and req.ctx
    if type(ctx) == "table" and ctx.vis_cmp then
      self.inflight[response.id] = nil
      ctx.vis_cmp(not response.error and response.result or nil)
      return
    end
    return handle(self, response, req)
  end
end

local function call(ls, method, params, win, handler)
  hook(ls)
  ls:call_method(method, params, win, { vis_cmp = handler })
end

local function trigger_characters(file)
  local set = {}
  for _, ls in ipairs(servers(file)) do
    for _, c in ipairs(ls.capabilities.completionProvider.triggerCharacters or {}) do
      set[c] = true
    end
  end
  return set
end

-- The session ----------------------------------------------------------------

-- The open menu: win, line, start (where the word began), base (path or buffer items),
-- lsp (items by server), shown (matched and sorted), pick (the picked row or nil), top
-- (first row shown), docs, trigger, manual, incomplete
local S
local serial = 0
local last -- the context at the last draw, to tell typing from moving
local skip -- an accepted completion's own insertion isn't typing
local dismissed -- { line, start } of a word <C-e> closed the menu on
local input = "" -- what was typed since the last draw; keys typed together share a draw
-- Characters a server lists as triggers that don't open the menu, as in blink.cmp
local BLOCKED = { [" "] = true, ["\t"] = true, ["\n"] = true }

local function close()
  S = nil
end

-- The word before the cursor, and the folder being typed if it's a path
local function context(win)
  local sel = win.selection
  local before = text_before(win.file, sel.pos)
  local dir, partial
  if M.sources.path then
    dir, partial = before:match("([~%w%._%-/]*/)([%w%._%-]*)$")
  end
  if dir then
    local lead = before:sub(1, #before - #dir - #partial):sub(-1)
    -- after a space, quote or bracket, not inside a//b or a // comment
    if dir:find("//") or not (lead == "" or lead:find("[%s\"'`(=,:<]")) then
      dir = nil
    end
  end
  local word = dir and partial or before:match("[%w_]*$")
  return { line = sel.line, pos = sel.pos, before = before, word = word, start = sel.pos - #word, dir = dir }
end

local function from_lsp(ls, item)
  if item.kind == SNIPPET then -- vis has no snippet engine
    return nil
  end
  local label = (item.label or ""):gsub("^%s+", "")
  if label:sub(1, 3) == "•" then -- clangd marks items that add an #include
    label = label:sub(4)
  end
  local edit = item.textEdit
  local details = item.labelDetails
  return {
    label = label,
    extra = details and details.detail,
    kind = item.kind or 1,
    filter = item.filterText or label,
    sort = item.sortText or label,
    rank = 1,
    text = edit and edit.newText or item.insertText or label,
    snippet = item.insertTextFormat == 2,
    detail = item.detail,
    doc = item.documentation,
    lsp = item,
    ls = ls,
  }
end

local function buffer_items(win)
  local file = win.file
  if file.size > M.max_size then
    return {}
  end
  local items, seen = {}, {}
  for word in file:content(0, file.size):gmatch("[%a_][%w_]*") do
    if #word >= M.buffer_min and not seen[word] then
      seen[word] = true
      items[#items + 1] = { label = word, kind = 1, filter = word, sort = word, rank = 3, text = word }
    end
  end
  return items
end

local function quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function path_items(win, dir)
  local base = dir
  if base:sub(1, 1) == "~" then
    base = (os.getenv("HOME") or "") .. base:sub(2)
  elseif base:sub(1, 1) ~= "/" then -- relative to the file's folder
    base = ((win.file.path or ""):match("^(.*)/") or ".") .. "/" .. base
  end
  local items = {}
  local ls = io.popen("ls -1Ap -- " .. quote(base) .. " 2>/dev/null")
  if not ls then
    return items
  end
  for entry in ls:lines() do
    local folder = entry:sub(-1) == "/"
    items[#items + 1] = { label = entry, kind = folder and FOLDER or FILE, filter = entry, sort = entry, rank = 2, text = entry }
  end
  ls:close()
  return items
end

-- An item's label as shown: without details, the name before its signature
local function label_of(item)
  if M.details then
    return item.label
  end
  local name = item.label:match("^([^(]*[^(%s])")
  return name or item.label
end

-- Matches the session's items against the typed word into S.shown
local function refilter(ctx)
  local query = ctx.word
  local lsp_labels, all = {}, {}
  for _, items in pairs(S.lsp) do
    for _, item in ipairs(items) do
      lsp_labels[item.label] = true
      all[#all + 1] = item
    end
  end
  for _, item in ipairs(S.base) do
    if item.rank ~= 3 or (not lsp_labels[item.label] and item.label ~= query) then
      all[#all + 1] = item
    end
  end
  local shown = {}
  for _, item in ipairs(all) do
    local score = fuzzy.match(query, item.filter)
    if score then
      item.score = score
      item.positions = select(2, fuzzy.match(query, label_of(item))) or {}
      shown[#shown + 1] = item
    end
  end
  fuzzy.sort(shown)
  if not M.details then -- overloads look the same without their signatures: keep the best
    local seen, once = {}, {}
    for _, item in ipairs(shown) do
      local key = label_of(item) .. "\0" .. item.kind
      if not seen[key] then
        seen[key] = true
        once[#once + 1] = item
      end
    end
    shown = once
  end
  S.shown = shown
  S.pick, S.top = nil, 1
end

local resolve

local function request_lsp(win, ctx, trigger, done)
  local id = S.id
  local list = servers(win.file)
  local pending = #list
  for _, ls in ipairs(list) do
    ls:send_did_change(win.file)
    local params = {
      textDocument = { uri = path_to_uri(win.file.path) },
      position = { line = ctx.line - 1, character = #ctx.before },
      context = trigger and { triggerKind = 2, triggerCharacter = trigger } or { triggerKind = 1 },
    }
    call(ls, "textDocument/completion", params, win, function(result)
      if not S or S.id ~= id then
        return
      end
      local list = type(result) == "table" and (result.items or result) or {}
      S.incomplete = S.incomplete or (type(result) == "table" and result.isIncomplete == true)
      local items = {}
      for _, raw in ipairs(list) do
        items[#items + 1] = from_lsp(ls, raw)
      end
      S.lsp[ls] = items
      local pick = S.pick and S.shown[S.pick]
      refilter(last or context(win))
      for i, item in ipairs(pick and S.shown or {}) do -- keep what was picked, by name: the answer is new items
        if item.label == pick.label and item.kind == pick.kind then
          S.pick = i
          break
        end
      end
      pending = pending - 1
      if done then
        if pending == 0 then
          done()
        end
      else
        vis:redraw()
      end
    end)
  end
  if done and #list == 0 then
    done()
  end
end

local function open(win, ctx, trigger, manual, done)
  serial = serial + 1
  S = { id = serial, win = win, line = ctx.line, start = ctx.start, lsp = {}, docs = M.docs, trigger = trigger, manual = manual }
  if ctx.dir then
    S.base = path_items(win, ctx.dir)
  else
    S.base = M.sources.buffer and buffer_items(win) or {}
  end
  refilter(ctx)
  if not ctx.dir and M.sources.lsp then
    request_lsp(win, ctx, trigger, done)
  elseif done then
    done()
  end
end

-- Asks the server for a picked item's docs, once, when the docs panel shows
function resolve(item)
  if not S or not S.docs or not item or not item.ls or item.resolving then
    return
  end
  item.resolving = true
  local cap = item.ls.capabilities.completionProvider
  if type(cap) ~= "table" or not cap.resolveProvider then
    return
  end
  call(item.ls, "completionItem/resolve", item.lsp, S.win, function(result)
    if type(result) == "table" then
      item.lsp = result
      item.detail = result.detail or item.detail
      item.doc = result.documentation or item.doc
      vis:redraw()
    end
  end)
end

-- An LSP position's byte offset
local function offset(file, position)
  local pos = 0
  for n = 1, position.line do
    pos = pos + #(file.lines[n] or "") + 1
  end
  return pos + position.character
end

local function accept(item)
  local win = S.win
  local file, sel = win.file, win.selection
  local text, cursor = item.text, nil
  if item.snippet then
    text, cursor = fuzzy.plain_snippet(text)
  end
  local finish = sel.pos
  local start = S.start
  local edit = item.lsp and item.lsp.textEdit
  local range = edit and (edit.range or edit.insert)
  if range and range.start.line == sel.line - 1 then -- the server's start; it ends at the cursor now
    start = math.min(finish, finish - #text_before(file, finish) + range.start.character)
  end
  file:delete(start, finish - start)
  file:insert(start, text)
  local pos = start + (cursor or #text)
  -- edits elsewhere, like an import the item needs, bottom up so positions hold
  local extra = {}
  for _, e in ipairs(item.lsp and item.lsp.additionalTextEdits or {}) do
    extra[#extra + 1] = { from = offset(file, e.range.start), to = offset(file, e.range["end"]), text = e.newText }
  end
  table.sort(extra, function(a, b)
    return a.from > b.from
  end)
  for _, e in ipairs(extra) do
    file:delete(e.from, e.to - e.from)
    file:insert(e.from, e.text)
    if e.from < pos then
      pos = pos + #e.text - (e.to - e.from)
    end
  end
  sel.pos = pos
  close()
  skip = true
end

-- Keys -------------------------------------------------------------------------

local function newline()
  local smartindent = find_module("vis-smartindent")
  if smartindent and smartindent.newline then
    smartindent.newline()
  else
    vis:feedkeys("<vis-insert-newline>")
  end
end

local function move(step)
  return function()
    if not S or #S.shown == 0 then
      return
    end
    local n = #S.shown
    S.pick = S.pick and (S.pick - 1 + step) % n + 1 or (step > 0 and 1 or n)
    if S.pick < S.top then
      S.top = S.pick
    elseif S.pick >= S.top + M.max_items then
      S.top = S.pick - M.max_items + 1
    end
    resolve(S.shown[S.pick])
  end
end

-- Taken from the window only while the menu shows, so they work as usual otherwise
local KEYS = {
  ["<Tab>"] = move(1),
  ["<C-n>"] = move(1),
  ["<Down>"] = move(1),
  ["<S-Tab>"] = move(-1),
  ["<C-p>"] = move(-1),
  ["<Up>"] = move(-1),
  ["<Enter>"] = function()
    if S and S.pick then
      accept(S.shown[S.pick])
    else
      close()
      newline()
    end
  end,
  ["<C-y>"] = function()
    if S and #S.shown > 0 then
      accept(S.shown[S.pick or 1])
    end
  end,
  ["<C-e>"] = function()
    if S then
      dismissed = { line = S.line, start = S.start }
      close()
    end
  end,
}

local keyed -- the window whose keys the menu holds

local function sync_keys()
  local want = S and S.shown and #S.shown > 0 and S.win or nil
  if keyed and keyed ~= want then
    for key in pairs(KEYS) do
      pcall(keyed.unmap, keyed, vis.modes.INSERT, key)
    end
    keyed = nil
  end
  if want and keyed ~= want then
    for key, fn in pairs(KEYS) do
      want:map(vis.modes.INSERT, key, fn, "vis-cmp")
    end
    keyed = want
  end
end

local function editing(win)
  if vis.mode ~= vis.modes.INSERT or #win.selections ~= 1 then
    return false
  end
  for w in vis:windows() do -- not a : or / prompt
    if w == win then
      return true
    end
  end
  return false
end

local function run_picker(rows, cmd)
  -- Vis 0.9's pipe takes a command and its input must come from a file.
  local ok, path = pcall(os.tmpname)
  if not ok then
    return nil, nil, path
  end
  local file, err = io.open(path, "w")
  local status, out
  if file then
    local written, write_error = file:write(table.concat(rows, "\n"), "\n")
    local closed, close_error = file:close()
    err = write_error or close_error
    if written and closed then
      status, out, err = vis:pipe(cmd .. " < " .. quote(path), false)
    end
  end
  os.remove(path)
  return status, out, err
end

local ANSI = { black = 0, red = 1, green = 2, yellow = 3, blue = 4, magenta = 5, cyan = 6, white = 7 }

local function fzf_color(style, attr)
  local value = style and style:match(attr .. ":([^,]+)")
  if not value then
    return nil
  end
  if value:match("^#%x%x%x%x%x%x$") then
    return value
  end
  return ANSI[value] and tostring(ANSI[value]) or nil
end

local function ansi_fore(style, bold)
  if not style then
    return bold and "\27[1m" or nil
  end
  local r, g, b = style:match("fore:#(%x%x)(%x%x)(%x%x)")
  local prefix = bold and "1;" or ""
  if r then
    return ("\27[%s38;2;%d;%d;%dm"):format(prefix, tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
  end
  local color = ANSI[style:match("fore:([^,]+)")]
  if color then
    return ("\27[%s%dm"):format(prefix, 30 + color)
  end
  return bold and "\27[1m" or nil
end

local function ansi_label(label, positions, match_ansi)
  if not match_ansi or not positions or #positions == 0 then
    return label
  end
  local lit = {}
  for _, b in ipairs(positions) do
    lit[b] = true
  end
  local out, byte, on = {}, 1, false
  for char in label:gmatch(utf8.charpattern) do
    local want = lit[byte] == true
    if want ~= on then
      out[#out + 1] = want and match_ansi or "\27[0m"
      on = want
    end
    out[#out + 1] = char
    byte = byte + #char
  end
  if on then
    out[#out + 1] = "\27[0m"
  end
  return table.concat(out)
end

local has_fzf

local function pick_menu(win, ctx)
  if vis.win ~= win or not editing(win) or win.selection.pos ~= ctx.pos or text_before(win.file, ctx.pos) ~= ctx.before then
    return close()
  end
  local session = S
  if #session.shown == 0 then
    close()
    return vis:info("vis-cmp: no matches")
  end
  if has_fzf == nil then
    local ok = os.execute("command -v fzf >/dev/null 2>&1")
    has_fzf = ok == true or ok == 0
  end
  local max_rows = math.max(1, math.floor(M.max_items))
  local cmd = ("vis-menu -b -l %d"):format(max_rows)
  local p = has_fzf and palette()
  local label_w, match_ansi = 0, nil
  if p then
    local colors = {}
    local fg = fzf_color(p.text, "fore")
    local sel = fzf_color(p.selected, "back")
    local menu = fzf_color(p.menu, "back")
    local hl = M.match and fzf_color(p.match, "fore")
    if fg then
      colors[#colors + 1] = "fg:" .. fg
      colors[#colors + 1] = "fg+:" .. fg .. ":bold"
    end
    if sel then
      colors[#colors + 1] = "bg+:" .. sel
    end
    if menu then
      colors[#colors + 1] = "gutter:" .. menu
    end
    if M.match and hl then
      colors[#colors + 1] = "hl:" .. hl .. ":bold"
      colors[#colors + 1] = "hl+:" .. hl .. ":bold"
      colors[#colors + 1] = "pointer:" .. hl
      colors[#colors + 1] = "prompt:" .. hl
    elseif not M.match then
      colors[#colors + 1] = "hl:-1:regular"
      colors[#colors + 1] = "hl+:-1:regular"
    end
    cmd = ("FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= fzf --ansi --no-sort --layout=reverse --info=hidden"
      .. " --height=%d --delimiter='\\t' --tabstop=1 --with-nth=2.. --nth=1")
      :format(max_rows + 2)
    if #colors > 0 then
      cmd = cmd .. " --color=" .. table.concat(colors, ",")
    end
    match_ansi = M.match and ansi_fore(p.match, true) or nil
    if M.kinds then
      for _, item in ipairs(session.shown) do
        label_w = math.min(40, math.max(label_w, len(label_of(item):gsub("%c", " "))))
      end
    end
  end
  local rows = {}
  for i, item in ipairs(session.shown) do
    local label = label_of(item):gsub("%c", " ")
    if p then
      local display = ansi_label(label, M.match and item.positions, match_ansi)
      if M.kinds then
        local kind = KINDS[item.kind] or "Text"
        local pad = string.rep(" ", math.max(1, label_w - len(label) + 1))
        local kind_ansi = ansi_fore(p.kind[kind])
        local kind_text = kind_ansi and (kind_ansi .. kind .. "\27[0m") or kind
        rows[i] = ("%d\t%s\t%s%s"):format(i, display, pad, kind_text)
      else
        rows[i] = ("%d\t%s"):format(i, display)
      end
    else
      rows[i] = ("%d. %s"):format(i, label)
    end
  end
  local status, out, err = run_picker(rows, cmd)
  if S ~= session then
    return
  end
  local index = status == 0 and out and tonumber(out:match("^(%d+)[\t.]"))
  local item = index and session.shown[index]
  if item then
    accept(item)
  else
    close()
    if err and err ~= "" then
      vis:info(err)
    end
  end
end

vis:map(vis.modes.INSERT, "<C- >", function()
  local win = vis.win
  if not win.text_pos then
    if editing(win) then
      local ctx = context(win)
      last = ctx
      open(win, ctx, nil, true, function() pick_menu(win, ctx) end)
    end
  elseif S and S.win == win and #S.shown > 0 then
    S.docs = not S.docs
    resolve(S.shown[S.pick or 1])
  else
    last = context(win)
    open(win, last, nil, true)
  end
end, "vis-cmp: open the completion menu, or toggle its docs")

-- Typing -------------------------------------------------------------------------

-- Opens, narrows or closes the menu after what changed since the last draw
local function update(win)
  if not editing(win) then
    close()
    last, input = nil, ""
    return
  end
  local ctx = context(win)
  local prev = last
  last = ctx
  local typed = input ~= "" and input or nil
  input = ""
  if skip then
    skip = false
    return
  end
  if prev and prev.pos == ctx.pos and prev.before == ctx.before then
    return -- only a redraw
  end
  local deleted = prev and prev.line == ctx.line and ctx.pos < prev.pos and prev.before:sub(1, #ctx.before) == ctx.before
  if S and S.win == win and S.line == ctx.line and ctx.start == S.start and (typed or deleted) then
    if ctx.word == "" and not S.trigger and not S.manual and not ctx.dir then
      close()
    else
      if S.incomplete and not ctx.dir then
        S.incomplete = false
        request_lsp(win, ctx, nil)
      end
      refilter(ctx)
    end
    return
  end
  close()
  if not typed then
    return
  end
  if dismissed and dismissed.line == ctx.line and dismissed.start == ctx.start then
    return
  end
  dismissed = nil
  local char = typed:sub(-1)
  if not M.auto then
    return
  elseif ctx.dir then
    open(win, ctx)
  elseif char:find("[%w_]") and #ctx.word >= M.min_chars then
    open(win, ctx)
  elseif not BLOCKED[char] and trigger_characters(win.file)[char] then
    open(win, ctx, char)
  end
end

-- Drawing ------------------------------------------------------------------------

-- The cursor's and the word's start's row and column on screen, or nil off screen
local function screen(win, ctx)
  local vp = win.viewport
  local vw = vp.width
  local tabwidth = math.max(1, win.options.tabwidth or 8)
  local lines = win.file.lines
  local row = 0
  for n = vp.lines.start, vp.lines.finish do
    if row >= vp.height then
      return nil
    end
    if n == ctx.line then
      local cursor = cells(ctx.before, tabwidth)
      local word = cells(ctx.before:sub(1, #ctx.before - #ctx.word), tabwidth)
      return row + cursor // vw, cursor % vw, word % vw
    end
    row = row + 1 + cells(lines[n] or "", tabwidth) // vw
  end
end

local function draw_row(win, x, y, item, label_w, kind_w, bg, p)
  local label = label_of(item)
  if len(label) > label_w then
    label = label:sub(1, utf8.offset(label, label_w) - 1) .. "…"
  end
  local lit = {}
  for _, b in ipairs(M.match and item.positions or {}) do
    lit[b] = true
  end
  put(win, x, y, " ", p.text .. "," .. bg)
  local col, run, run_lit, byte = x + 1, "", false, 1
  local function flush()
    if run ~= "" then
      put(win, col, y, run, (run_lit and p.match or p.text) .. "," .. bg)
      col = col + len(run)
      run = ""
    end
  end
  for char in label:gmatch(utf8.charpattern) do
    local on = lit[byte] == true
    if on ~= run_lit then
      flush()
      run_lit = on
    end
    run = run .. char
    byte = byte + #char
  end
  flush()
  local extra = M.details and item.extra and item.extra:gsub("%s+", " ")
  local room = x + 1 + label_w - col
  if extra and room > 1 then
    if len(extra) > room then
      extra = extra:sub(1, utf8.offset(extra, room) - 1) .. "…"
    end
    put(win, col, y, extra, p.extra .. "," .. bg)
    col = col + len(extra)
  end
  local gap = M.kinds and 3 or 2 -- before the kind, or the row's last pad
  put(win, col, y, string.rep(" ", x + label_w + gap - col), p.text .. "," .. bg)
  if M.kinds then
    local kind = KINDS[item.kind] or "Text"
    put(win, x + label_w + 3, y, kind .. string.rep(" ", kind_w - #kind + 1), p.kind[kind] .. "," .. bg)
  end
end

-- A code line's tokens as { text, style } runs, colored by vis's lexer for lang (a fenced
-- block's language, else the file's) and the theme, like the buffer itself
local function code_runs(win, text, lang, p)
  local lexers = vis.lexers
  local lexer
  for _, name in ipairs({ lang ~= true and lang or nil, win.syntax }) do
    local ok, found = pcall(lexers.load, name, nil, true)
    if ok and found then
      lexer = found
      break
    end
  end
  if not lexer then
    return { { text, p.text } }
  end
  local runs, tokens, from = {}, lexer:lex(text, 1), 1
  for i = 1, #tokens, 2 do
    local spec = lexers["STYLE_" .. tokens[i]:upper():gsub("%.", "_")]
    local fore = type(spec) == "string" and spec:match("fore:([^,]+)")
    runs[#runs + 1] = { text:sub(from, tokens[i + 1] - 1), fore and "fore:" .. fore or p.text }
    from = tokens[i + 1]
  end
  if from <= #text then
    runs[#runs + 1] = { text:sub(from), p.text }
  end
  return runs
end

local function draw_docs(win, x0, mx, mw, y, vw, vh, item, p)
  -- the wider side of the menu, wrapping to the room there
  local right, left = vw - (mx + mw + 1), mx - 1
  local width = math.min(M.doc_width, math.max(right, left)) - 2
  if width < 18 then
    return
  end
  local lines = {}
  for _, l in ipairs(M.details and fuzzy.doc_lines(item.detail, width, 4) or {}) do
    lines[#lines + 1] = { l, p.detail }
  end
  local doc, code = fuzzy.doc_lines(item.doc, width, M.doc_height - #lines)
  for i, l in ipairs(doc) do
    lines[#lines + 1] = { l, p.text, code[i] }
  end
  if #lines == 0 then
    return
  end
  local w = 0
  for _, l in ipairs(lines) do
    w = math.max(w, len(l[1]))
  end
  w = w + 2
  local x = right >= w and mx + mw + 1 or (left >= w and mx - w - 1) or (right >= left and mx + mw + 1 or 0)
  for r = 1, math.min(#lines, vh - y) do
    local text, style, lang = lines[r][1], lines[r][2], lines[r][3]
    local row, col = y + r - 1, x0 + x + 1
    put(win, x0 + x, row, " " .. text .. string.rep(" ", w - 1 - len(text)), style .. "," .. p.menu)
    for _, run in ipairs(lang and M.doc_code and code_runs(win, text, lang, p) or {}) do
      if run[1] ~= "" then
        put(win, col, row, run[1], run[2] .. "," .. p.menu)
        col = col + len(run[1])
      end
    end
  end
end

local function draw(win)
  if not S or S.win ~= win or #S.shown == 0 or not last then
    return
  end
  local vp = win.viewport
  local vw, vh = vp.width, vp.height
  local crow, _, wcol = screen(win, last)
  if not crow then
    return
  end
  local rows = math.min(#S.shown, M.max_items)
  -- below the cursor, or above when it doesn't fit there and fits better above
  local below = vh - crow - 1
  local y
  if below >= rows or below >= crow then
    y, rows = crow + 1, math.min(rows, below)
  else
    rows = math.min(rows, crow)
    y = crow - rows
  end
  if rows <= 0 then
    return
  end
  S.top = math.max(1, math.min(S.top, #S.shown - rows + 1))
  if S.pick and S.pick >= S.top + rows then
    S.top = S.pick - rows + 1
  end
  local label_w, kind_w = 1, 4
  for i = S.top, S.top + rows - 1 do
    local item = S.shown[i]
    label_w = math.max(label_w, len(label_of(item)) + (M.details and item.extra and len(item.extra) or 0))
    kind_w = math.max(kind_w, #(KINDS[item.kind] or "Text"))
  end
  label_w = math.min(label_w, M.max_label)
  local width = label_w + 2 + (M.kinds and kind_w + 2 or 0)
  local x = math.max(0, math.min(wcol - 1, vw - width))
  local x0 = win.width - vw
  local p = palette()
  for r = 0, rows - 1 do
    local i = S.top + r
    draw_row(win, x0 + x, y + r, S.shown[i], label_w, kind_w, i == S.pick and p.selected or p.menu, p)
  end
  if S.docs then
    draw_docs(win, x0, x, width, y, vw, vh, S.shown[S.pick or 1], p)
  end
end

-- First, so plugins that take a key (vis-autoclose's brackets) don't hide it from us
vis.events.subscribe(vis.events.INPUT, function(key)
  local win = vis.win
  if win and win.text_pos then
    input = input .. key
  elseif S then
    close()
  end
end, 1)

-- After the other plugins' UI_DRAW handlers, so the menu goes on top of their text
vis.events.subscribe(vis.events.UI_DRAW, function()
  local win = vis.win
  if not win or not win.text_pos then
    return
  end
  update(win)
  sync_keys()
  draw(win)
end)

vis.events.subscribe(vis.events.WIN_CLOSE, function(win)
  if S and S.win == win then
    close()
  end
  if keyed == win then
    keyed = nil
  end
end)

return M
