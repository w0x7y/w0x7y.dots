-- vis-peek: K on a name shows where it's defined, in a popup under the cursor: where a
-- variable is created, a function's whole source, with the comment above it and its file
-- and line, highlighted like the buffer. K again, <Escape> or moving the cursor closes
-- it. The language server finds the definition (through vis-lspc); the popup draws with
-- win:text_pos, from vis-gitsigns' patch. Stock vis opens a preview split.
local source_dir = debug.getinfo(1, "S").source:sub(2):match("(.*/)") or "./"
local extent = dofile(source_dir .. "extent.lua")
local ui = vis.ui

local M = {}

M.max_lines = 30 -- source lines shown; a longer definition ends with how many more
M.max_width = 100 -- the popup's cells, at most
M.docs = 8 -- comment lines above the definition shown with it, 0 for none
-- Styles, each overriding the theme: popup (its background), title, number, current
-- (the definition's own line number) and text. Code takes the theme's syntax colors
M.styles = {}

local STYLE = ui.style_push and ui:style_push() or 58

local function define_style(win, spec)
  if ui.style_define then
    return ui:style_define(STYLE, spec)
  end
  return win:style_define(STYLE, spec)
end

local function theme(key, attr)
  local spec = vis.lexers[key]
  return type(spec) == "string" and spec:match(attr .. ":([^,]+)") or nil
end

-- The styles for this draw: the popup takes the cursor line's background, like a menu
local function palette()
  local s = M.styles
  return {
    popup = s.popup or ("back:" .. (theme("STYLE_CURSOR_LINE", "back") or theme("STYLE_SELECTION", "back") or "black")),
    title = s.title or ("fore:" .. (theme("STYLE_COMMENT", "fore") or "white") .. ",bold"),
    number = s.number or ("fore:" .. (theme("STYLE_LINENUMBER", "fore") or theme("STYLE_COMMENT", "fore") or "white")),
    current = s.current or ("fore:" .. (theme("STYLE_LINENUMBER_CURSOR", "fore") or theme("STYLE_DEFAULT", "fore") or "white") .. ",bold"),
    text = s.text or ("fore:" .. (theme("STYLE_DEFAULT", "fore") or "white")),
  }
end

local function put(win, x, y, text, spec)
  define_style(win, spec)
  win:text_pos(STYLE, x, y, text)
end

local function len(text)
  return utf8.len(text) or #text
end

local function cells(text, tabwidth)
  return len(extent.expand(text, tabwidth))
end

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

-- Language servers -------------------------------------------------------------

local function path_to_uri(path)
  return "file://" .. path:gsub("[^%w/%-%._~]", function(c)
    return string.format("%%%02X", c:byte())
  end)
end

-- The first of vis-lspc's servers for the file with a capability (definitionProvider, ...)
local function server(file, capability)
  local lspc = find_module("vis-lspc")
  local open = lspc and lspc.open_files and file.path and lspc.open_files[file.path]
  for ls in pairs(open and open.language_servers or {}) do
    if ls.initialized and ls.capabilities and ls.capabilities[capability] then
      return ls
    end
  end
end

-- Answers to our requests come to handler(result) instead of vis-lspc's own handling
local function hook(ls)
  if ls.vis_peek_hooked then
    return
  end
  ls.vis_peek_hooked = true
  local handle = ls.handle_method_response
  function ls:handle_method_response(response, req)
    local ctx = req and req.ctx
    if type(ctx) == "table" and ctx.vis_peek then
      self.inflight[response.id] = nil
      ctx.vis_peek(not response.error and response.result or nil)
      return
    end
    return handle(self, response, req)
  end
end

-- Source -------------------------------------------------------------------------

local function detect_syntax(path, first_line)
  local name = path:match("[^/]+$") or path
  local lexers = vis.lexers
  local filetypes = vis.ftdetect and vis.ftdetect.filetypes or {}
  local syntax
  if lexers and lexers.detect then
    syntax = lexers.detect(name, first_line or "") or lexers.detect(name:lower(), "")
  end
  if not syntax then
    for lang, ft in pairs(filetypes) do
      if type(ft) == "table" then
        for _, patterns in ipairs({ ft.name or {}, ft.ext or {} }) do
          for _, pattern in ipairs(patterns) do
            if name:find(pattern) or path:find(pattern) then
              return ft.lexer or ft.alt_name or lang
            end
          end
        end
      end
    end
  end
  local ft = syntax and rawget(filetypes, syntax)
  return ft and (ft.lexer or ft.alt_name) or syntax
end

-- A file's lines: the open buffer's, unsaved edits and all, else the file on disk
local function reader(path)
  for win in vis:windows() do
    if win.file.path == path then
      local lines = win.file.lines
      return function(i)
        return i >= 1 and i <= #lines and lines[i] or nil
      end, win.syntax or detect_syntax(path, lines[1]), true
    end
  end
  local lines, f = {}, io.open(path)
  if f then
    for l in f:lines() do
      lines[#lines + 1] = l
    end
    f:close()
  end
  return function(i)
    return lines[i]
  end, detect_syntax(path, lines[1])
end

-- Lines of code as { text, style } runs per line, colored like the buffer: tree-sitter
-- (vis-ts-highlight) or else vis's lexer, then the server's semantic tokens
-- (vis-semantic-tokens) when the code comes from an open file (sem: { path, first byte }).
-- The lines go together, so a comment or string spanning them stays one
local function highlight(code, syntax, p, sem)
  local text = table.concat(code, "\n")
  local styles = {} -- by byte from 1: the run's style
  local function paint(ranges) -- { from, to, style } from 0, to exclusive; a later one wins
    for _, r in ipairs(ranges or {}) do
      for b = r[1] + 1, r[2] do
        styles[b] = r[3]
      end
    end
  end
  local treesitter = find_module("vis-ts-highlight")
  local ranges = treesitter and treesitter.styles_for and syntax and treesitter.styles_for(text, syntax)
  if ranges then
    paint(ranges)
  else
    local lexers = vis.lexers
    local ok, lexer = pcall(lexers.load, syntax, nil, true)
    if ok and lexer and syntax then
      local tokens, from = lexer:lex(text, 1), 1
      for i = 1, #tokens, 2 do
        local spec = lexers["STYLE_" .. tokens[i]:upper():gsub("%.", "_")]
        for b = from, tokens[i + 1] - 1 do
          styles[b] = type(spec) == "string" and spec ~= "" and spec or nil
        end
        from = tokens[i + 1]
      end
    end
  end
  local semantic = sem and find_module("vis-semantic-tokens")
  if semantic and semantic.styles_for then
    paint(semantic.styles_for(sem[1], sem[2], text))
  end
  local lines, byte = {}, 1
  for _, line in ipairs(code) do
    local runs, run, style = {}, "", nil
    for char in line:gmatch(utf8.charpattern) do
      local s = styles[byte] or p.text
      if s ~= style and run ~= "" then
        runs[#runs + 1] = { run, style }
        run = ""
      end
      style, run = s, run .. char
      byte = byte + #char
    end
    if run ~= "" then
      runs[#runs + 1] = { run, style }
    end
    lines[#lines + 1] = runs
    byte = byte + 1 -- the newline
  end
  return lines
end

-- The popup ---------------------------------------------------------------------

local P -- the open popup: win, pos (the cursor when it opened), rows once the answer came
local serial = 0

local function close()
  local preview = P and P.preview
  P = nil
  if preview and not preview:close(true) and vis.win == preview then
    -- The source was closed and the preview is the only window left.
    vis:command("q!")
  end
end

local function current()
  local win = P and P.win
  return win and vis.win == win and vis.mode == vis.modes.NORMAL and win.selection.pos == P.pos
end

local function present(popup)
  if not current() then
    return close()
  end
  local session = P
  local win = session.win
  session.popup = popup
  if not win.text_pos then
    local text = popup.hover and table.concat(popup.lines, "\n")
      or popup.title .. "\n\n" .. table.concat(popup.code, "\n")
    if popup.more and popup.more > 0 then
      text = text .. "\n… " .. popup.more .. " more lines"
    end
    -- WIN_OPEN handlers can redraw while the split temporarily has focus.
    session.opening = true
    if vis:command("open") and vis.win ~= win then
      local preview = vis.win
      session.preview = preview
      preview.file:insert(0, text .. "\n")
      preview.file.modified = false
      if not popup.hover and popup.syntax then
        preview:set_syntax(popup.syntax)
      end
      preview.selection.pos = 0
      vis.win = win
    else
      close()
    end
    session.opening = nil
  end
  vis:redraw()
end

-- A path as the title shows it: from the working folder or ~, else its last two parts
local function short(path)
  local cwd, home = os.getenv("PWD") or "", os.getenv("HOME") or ""
  if cwd ~= "" and path:sub(1, #cwd + 1) == cwd .. "/" then
    return path:sub(#cwd + 2)
  elseif home ~= "" and path:sub(1, #home + 1) == home .. "/" then
    return "~/" .. path:sub(#home + 2)
  end
  return path:match("([^/]+/[^/]+)$") and "…/" .. path:match("([^/]+/[^/]+)$") or path
end

-- Rows for a definition at path:line: a title, then the comment above it and its
-- source, each with its line number
local function build(path, line, last, tabwidth)
  local get, syntax, open = reader(path)
  if not get(line) then
    return nil
  end
  line = extent.code_line(get, line, 20)
  last = math.max(last or line, extent.extent(get, line, tabwidth, M.max_lines))
  local first = M.docs > 0 and extent.docs_above(get, line, M.docs) or line
  local shown = math.min(last, first + M.max_lines - 1)
  local code = {}
  for i = first, shown do
    code[#code + 1] = get(i)
  end
  local sem -- where the code starts in an open file, for its semantic tokens
  if open then
    local byte = 0
    for i = 1, first - 1 do
      byte = byte + #get(i) + 1
    end
    sem = { path, byte }
  end
  return { title = short(path) .. ":" .. line, first = first, line = line, code = code, more = last - shown, syntax = syntax, tabwidth = tabwidth, sem = sem }
end

-- The server's hover docs for the name, when it has no definition to show
local function hover(win, ls, params, id)
  if not ls then
    close()
    vis:info("vis-peek: no definition or hover here")
    return vis:redraw()
  end
  hook(ls)
  ls:call_method("textDocument/hover", params, win, {
    vis_peek = function(result)
      if not P or P.id ~= id or not current() then
        return
      end
      local text = extent.hover_text(type(result) == "table" and result.contents)
      local width = math.min(M.max_width, win.viewport.width) - 3
      local lines, code = extent.markdown(text, math.max(10, width), M.max_lines)
      if #lines == 0 then
        close()
        vis:info("vis-peek: no definition or hover here")
      else
        local tabwidth = math.max(1, win.options.tabwidth or 8)
        return present({ hover = true, lines = lines, code = code, syntax = win.syntax, tabwidth = tabwidth })
      end
      vis:redraw()
    end,
  })
end

local function peek()
  local win = vis.win
  if P and P.win == win then
    close()
    return
  end
  local ls, hover_ls = server(win.file, "definitionProvider"), server(win.file, "hoverProvider")
  if not ls and not hover_ls then
    vis:info("vis-peek: no language server here")
    return
  end
  serial = serial + 1
  local id, sel = serial, win.selection
  P = { id = id, win = win, pos = sel.pos }
  ls = ls or hover_ls
  ls:send_did_change(win.file)
  local params = {
    textDocument = { uri = path_to_uri(win.file.path) },
    position = { line = sel.line - 1, character = #text_before(win.file, sel.pos) },
  }
  if not ls.capabilities.definitionProvider then
    return hover(win, hover_ls, params, id)
  end
  hook(ls)
  ls:call_method("textDocument/definition", params, win, {
    vis_peek = function(result)
      if not P or P.id ~= id or not current() then
        return
      end
      local path, line, last = extent.location(result)
      local popup = path and build(path, line, last, math.max(1, win.options.tabwidth or 8))
      if not popup then -- no definition: the hover docs, if the server has some
        return hover(win, hover_ls, params, id)
      end
      present(popup)
    end,
  })
end

M.peek = peek -- what K runs, to map another key to it
vis:map(vis.modes.NORMAL, "K", peek, "vis-peek: show the definition under the cursor")

local keyed -- the window whose <Escape> closes the popup

local function sync_keys()
  local want = P and P.popup and P.win or nil
  if keyed and keyed ~= want then
    pcall(keyed.unmap, keyed, vis.modes.NORMAL, "<Escape>")
    keyed = nil
  end
  if want and keyed ~= want then
    want:map(vis.modes.NORMAL, "<Escape>", close, "vis-peek: close")
    keyed = want
  end
end

-- The cursor's row and column on screen, or nil off screen
local function screen(win, pos)
  local vp = win.viewport
  local vw = vp.width
  local tabwidth = math.max(1, win.options.tabwidth or 8)
  local sel = win.selection
  local lines = win.file.lines
  local row = 0
  for n = vp.lines.start, vp.lines.finish do
    if row >= vp.height then
      return nil
    end
    if n == sel.line then
      local col = cells(text_before(win.file, pos), tabwidth)
      return row + col // vw, col % vw
    end
    row = row + 1 + cells(lines[n] or "", tabwidth) // vw
  end
end

local function draw(win)
  local popup = P.popup
  local vp = win.viewport
  local vw, vh = vp.width, vp.height
  local crow, ccol = screen(win, P.pos)
  if not crow then
    return
  end
  local p = palette()
  local rows = {}
  if popup.hover then -- docs: each code block highlighted whole, the rest plain
    local i = 1
    while i <= #popup.lines do
      local lang, j = popup.code[i], i
      while j < #popup.lines and popup.code[j + 1] == lang do
        j = j + 1
      end
      local block = { table.unpack(popup.lines, i, j) }
      local runs = lang and highlight(block, lang ~= true and lang or popup.syntax, p) or {}
      for k, line in ipairs(block) do
        rows[#rows + 1] = { { " ", p.text }, table.unpack(runs[k] or { { line, p.text } }) }
      end
      i = j + 1
    end
  else
    rows[1] = { { " " .. popup.title, p.title } }
    local numw = #tostring(popup.first + #popup.code - 1)
    for i, line in ipairs(highlight(popup.code, popup.syntax, p, popup.sem)) do
      local n = popup.first + i - 1
      rows[#rows + 1] = { { string.format(" %" .. numw .. "d ", n), n == popup.line and p.current or p.number }, table.unpack(line) }
    end
    if popup.more > 0 then
      rows[#rows + 1] = { { string.rep(" ", numw + 2) .. "… " .. popup.more .. " more lines", p.number } }
    end
  end
  -- each row's cells, tabs expanded
  local width = 0
  for _, row in ipairs(rows) do
    local col = 0
    for _, run in ipairs(row) do
      run[1] = extent.expand(run[1], popup.tabwidth)
      col = col + len(run[1])
    end
    width = math.max(width, col + 1)
  end
  width = math.min(width, M.max_width, vw)
  -- below the cursor, or above when it fits better there
  local below = vh - crow - 1
  local y, height
  if below >= #rows or below >= crow then
    y, height = crow + 1, math.min(#rows, below)
  else
    height = math.min(#rows, crow)
    y = crow - height
  end
  if height <= 0 then
    return
  end
  -- short of rows: the comment above gives way first, so the definition shows
  local spare = popup.hover and 0 or math.min(#rows - height, popup.line - popup.first)
  if spare > 0 then
    for _ = 1, spare do
      table.remove(rows, 2)
    end
  end
  local x = math.max(0, math.min(ccol, vw - width))
  local x0 = win.width - vw
  for r = 1, height do
    local col = 0
    put(win, x0 + x, y + r - 1, string.rep(" ", width), p.text .. "," .. p.popup)
    for _, run in ipairs(rows[r]) do
      local room = width - 1 - col
      if room <= 0 then
        break
      end
      local text = run[1]
      if len(text) > room then
        text = text:sub(1, utf8.offset(text, room) - 1) .. "…"
      end
      put(win, x0 + x + col, y + r - 1, text, run[2] .. "," .. p.popup)
      col = col + len(text)
    end
  end
end

vis.events.subscribe(vis.events.UI_DRAW, function()
  if P and P.opening then
    return
  end
  if P and not current() then
    local had_preview = P.preview ~= nil
    close()
    if had_preview then
      -- UI_DRAW runs after Vis has already drawn the split into this frame.
      return vis:redraw()
    end
  end
  sync_keys()
  if P and P.popup and P.win.text_pos then
    draw(P.win)
  end
end)

vis.events.subscribe(vis.events.WIN_CLOSE, function(win)
  if P and P.preview == win then
    P = nil
  elseif P and P.win == win then
    if P.preview then
      -- Let Vis finish closing this window before closing the preview.
      P.win = nil
    else
      P = nil
    end
  end
  if keyed == win then
    keyed = nil
  end
end)

return M
