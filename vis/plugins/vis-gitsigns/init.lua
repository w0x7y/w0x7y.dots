-- vis-gitsigns: marks lines changed since the git index in the line numbers
local ui = vis.ui

local function define_style(win, id, spec)
  if ui.style_define then
    return ui:style_define(id, spec)
  end
  return win:style_define(id, spec)
end

local M = {}

M.display = "number" -- or :set gitsigns <display>
-- {color} is the kind's color, {tint} it faded into M.base by M.opacity, and
-- {text} what stays readable on the tint: the color, or M.base under a strong tint
M.displays = {
  number = "fore:{color},bold", -- the number
  bar = "back:{tint}", -- the gap before the text
  background = "fore:{text},bold,back:{tint}", -- behind the number
  sign = "back:{color}", -- a bar and a shaded cell before the number, like gitsigns.nvim
}
M.colors = { add = "green", change = "blue", removed = "red" } -- removed marks the line above
M.shade = nil -- the sign display's cell after the bar, as #rrggbb: the theme sets it
M.opacity = 0.35 -- how much of the color a tint keeps, 0 to 1
M.base = nil -- the background tints fade into, as #rrggbb: the theme sets it
M.max_size = 1024 * 1024 -- bigger files get no signs
M.max_edits = 400 -- a diff that needs more edits is shown as one change
-- The cursor line's last commit after its end, like gitsigns.nvim's current_line_blame.
-- Needs a vis with win:text_pos (patches/text_pos.patch)
M.blame = false
M.blame_style = "italics"
M.blame_after = nil -- function(win, line): cells other text already takes after that line's end

-- One id, redefined per kind: applying a style copies it into the cells
local STYLE = ui.style_push and ui:style_push() or 62

-- By path: base (the index's lines) and the last diff's content, lines,
-- marks (by line: "add" or "change") and removed
local state = {}

-- The lines of a text
local function split(text)
  local lines = {}
  local pos = 1
  while true do
    local newline = text:find("\n", pos, true)
    if not newline then
      lines[#lines + 1] = text:sub(pos)
      return lines
    end
    lines[#lines + 1] = text:sub(pos, newline - 1)
    pos = newline + 1
  end
end

-- Myers' diff: the deleted indices of a and inserted ones of b, nil past limit edits
local function myers(a, b, limit)
  local n, m = #a, #b
  local v, trace = { [1] = 0 }, {}
  for d = 0, math.min(n + m, limit) do
    local vd = {}
    for k = -d, d, 2 do
      local x
      if k == -d or (k ~= d and v[k - 1] < v[k + 1]) then
        x = v[k + 1] -- down: insert from b
      else
        x = v[k - 1] + 1 -- right: delete from a
      end
      local y = x - k
      while x < n and y < m and a[x + 1] == b[y + 1] do
        x, y = x + 1, y + 1
      end
      vd[k] = x
      if x >= n and y >= m then
        trace[d] = vd
        local deleted, inserted = {}, {}
        for back = d, 1, -1 do
          local prev, kk = trace[back - 1], x - y
          local down = kk == -back or (kk ~= back and prev[kk - 1] < prev[kk + 1])
          local pk = down and kk + 1 or kk - 1
          local px = prev[pk]
          local py = px - pk
          if down then
            inserted[py + 1] = true
          else
            deleted[px + 1] = true
          end
          x, y = px, py
        end
        return deleted, inserted
      end
    end
    trace[d] = vd
    v = vd
  end
end

-- Calls hunk(first_b, last_b, first_a, last_a) for each run of edits, in order
local function hunks(n, m, deleted, inserted, hunk)
  local i, j = 1, 1
  while i <= n or j <= m do
    if i <= n and j <= m and not deleted[i] and not inserted[j] then
      i, j = i + 1, j + 1
    else
      local first_i, first_j = i, j
      while (i <= n and deleted[i]) or (j <= m and inserted[j]) do
        if i <= n and deleted[i] then
          i = i + 1
        end
        if j <= m and inserted[j] then
          j = j + 1
        end
      end
      if i == first_i and j == first_j then
        return -- the lists ended unevenly: not a diff of them
      end
      hunk(first_j, j - 1, first_i, i - 1)
    end
  end
end

-- Diffs content against the base into st's marks
local function compute(st, content)
  local lines = split(content)
  local base, n, m = st.base, #st.base, #lines
  local pre, suf = 0, 0 -- the common lines at the start and the end
  while pre < n and pre < m and base[pre + 1] == lines[pre + 1] do
    pre = pre + 1
  end
  while suf < n - pre and suf < m - pre and base[n - suf] == lines[m - suf] do
    suf = suf + 1
  end
  local a, b = {}, {}
  for i = pre + 1, n - suf do
    a[#a + 1] = base[i]
  end
  for j = pre + 1, m - suf do
    b[#b + 1] = lines[j]
  end

  local deleted, inserted = myers(a, b, M.max_edits)
  if not deleted then -- too different: one change for all of it
    deleted, inserted = {}, {}
    for i = 1, #a do
      deleted[i] = true
    end
    for j = 1, #b do
      inserted[j] = true
    end
  end

  -- a text ending in a newline splits into an empty last line vis doesn't show
  local shown = (m > 1 and lines[m] == "") and m - 1 or m
  local marks, removed = {}, {}
  hunks(#a, #b, deleted, inserted, function(first, last, first_old, last_old)
    for j = first, last do -- new lines past the old ones are added
      marks[pre + j] = first_old + j - first <= last_old and "change" or "add"
    end
    if last_old - first_old > last - first then -- more lines went than came
      removed[math.min(math.max(pre + last, 1), shown)] = true
    end
  end)
  st.content, st.lines, st.marks, st.removed = content, lines, marks, removed
  st.blame = {} -- by line: the text, or false for none
end

local function quote(s)
  return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- A path's folder, for git -C, and file name
local function where(path)
  local dir, name = path:match("^(.*)/([^/]+)$")
  if not dir then
    return ".", path
  end
  return dir == "" and "/" or dir, name
end

-- The file's version in the git index, if any
local function load_base(file)
  local path = file and file.path
  if not path then
    return
  end
  local dir, name = where(path)
  local git = io.popen("git -C " .. quote(dir) .. " show " .. quote(":./" .. name) .. " 2>/dev/null </dev/null")
  local text = git:read("a")
  local base = git:close() and split(text) or nil
  state[path] = { base = base }
end

-- A file's signs, diffed again when it changed
local function signs(file)
  local st = file and file.path and state[file.path]
  if not st or not st.base or file.size > M.max_size then
    return nil
  end
  local content = file:content(0, file.size)
  if content ~= st.content then
    compute(st, content)
  end
  return st
end

-- The sign display needs two blank cells before the longest number, and vis
-- right-aligns numbers in at least numberwidth cells: 0 hands it back to vis.
-- shortcut: owns numberwidth, so a :set numberwidth is undone; track ours if one is wanted
local function reserve(win, st)
  local want = (st and M.display == "sign") and #tostring(#st.lines) + 3 or 0
  if win.options.numberwidth ~= want then
    win.options.numberwidth = want
  end
  return want
end

vis.events.subscribe(vis.events.FILE_OPEN, load_base)
vis.events.subscribe(vis.events.WIN_OPEN, function(win) -- before the first draw
  reserve(win, signs(win.file))
end)
vis.events.subscribe(vis.events.FILE_SAVE_POST, load_base)
vis.events.subscribe(vis.events.FILE_CLOSE, function(file)
  if file.path then
    state[file.path] = nil
  end
end)

-- "3 days ago" for a unix time
local function ago(time)
  local secs = os.time() - time
  for _, unit in ipairs({ { 31536000, "year" }, { 2592000, "month" }, { 604800, "week" }, { 86400, "day" }, { 3600, "hour" }, { 60, "minute" } }) do
    local n = math.floor(secs / unit[1])
    if n >= 1 then
      return n .. " " .. unit[2] .. (n > 1 and "s" or "") .. " ago"
    end
  end
  return "just now"
end

-- "author, 3 days ago - summary" from git blame --porcelain, false if it has none
local function blame_text(out)
  local hash = out:match("^(%x+) ")
  if not hash then
    return false
  elseif not hash:find("[^0]") then
    return "Not committed yet"
  end
  local author, time = out:match("\nauthor ([^\n]*)"), tonumber(out:match("\nauthor%-time (%d+)"))
  return string.format("%s, %s - %s", author, time and ago(time) or "?", out:match("\nsummary ([^\n]*)") or "")
end

-- By process name: the blame runs in flight
local requests, serial = {}, 0

-- Blames a line of the buffer as it is now, in the background. The text goes
-- through a file: vis kills a process whose stdin it closes
local function request_blame(file, st, line)
  local tmp = os.tmpname()
  local f = io.open(tmp, "w")
  if not f then
    return
  end
  f:write(st.content)
  f:close()
  local dir, name = where(file.path)
  serial = serial + 1
  local id = "vis-gitsigns-blame-" .. serial
  local cmd = "git -C " .. quote(dir) .. " blame --porcelain -L " .. line .. ",+1 --contents " .. quote(tmp) .. " -- " .. quote(name)
  local fd = vis:communicate(id, cmd)
  if not fd then
    os.remove(tmp)
    return
  end
  -- fd stays referenced: vis kills the process when it's collected
  requests[id] = { st = st, line = line, content = st.content, out = {}, tmp = tmp, fd = fd }
  st.pending = id
end

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, kind, code, out)
  local req = requests[name]
  if not req then
    return -- another plugin's process: returning a value would stop its handler
  end
  if kind == "STDOUT" then
    req.out[#req.out + 1] = out
  elseif kind == "EXIT" or kind == "SIGNAL" then
    requests[name] = nil
    os.remove(req.tmp)
    local st = req.st
    if st.pending == name then
      st.pending = nil
    end
    if st.content == req.content then -- else the buffer changed: blame it again
      st.blame[req.line] = kind == "EXIT" and code == 0 and blame_text(table.concat(req.out))
    end
    vis:redraw()
  end
end)

vis.events.subscribe(vis.events.QUIT, function() -- quitting while a blame runs
  for _, req in pairs(requests) do
    os.remove(req.tmp)
  end
end)

-- A line's width in cells, to follow wrapped lines
local function width(line, tabwidth)
  if not line:find("\t", 1, true) then
    return utf8.len(line) or #line
  end
  local col = 0
  for char in line:gmatch("[%z\1-\127\192-\255][\128-\191]*") do
    col = char == "\t" and col + tabwidth - col % tabwidth or col + 1
  end
  return col
end

-- Blends #rrggbb a towards b by t, rounding half up
local function mix(a, b, t)
  local out = "#"
  for i = 2, 6, 2 do
    local x, y = tonumber(a:sub(i, i + 1), 16), tonumber(b:sub(i, i + 1), 16)
    out = out .. string.format("%02x", math.floor(x + (y - x) * t + 0.5))
  end
  return out
end

local function hex(s)
  return type(s) == "string" and s:match("^#%x%x%x%x%x%x$") ~= nil
end

-- A display's style for a color; a named color or no base can't fade
local function style_for(display, color)
  local tint, text = color, M.base or color
  if hex(color) and hex(M.base) then
    local opacity = math.max(0, math.min(1, M.opacity))
    tint = mix(M.base, color, opacity)
    text = opacity > 0.6 and M.base or color
  end
  local values = { color = color, tint = tint, text = text }
  return (display:gsub("{(%a+)}", values))
end

vis:option_register("gitsigns", "string", function(display)
  if not M.displays[display] then
    vis:info("gitsigns: number, bar, background or sign")
    return false
  end
  M.display = display
  for win in vis:windows() do
    reserve(win, signs(win.file))
  end
  return true
end, "Git signs display: number, bar, background or sign")

-- Styles cells x to last (or just x) of the rows in one style, drawing text in
-- them if given: that needs a vis with patches/text_pos.patch
local function paint(win, spec, rows, x, last, text)
  if #rows > 0 then
    define_style(win, STYLE, spec)
    for _, y in ipairs(rows) do
      for col = x, last or x do
        if text then
          win:text_pos(STYLE, col, y, text)
        else
          win:style_pos(STYLE, col, y)
        end
      end
    end
  end
end

-- Draws a line's blame two cells after its end (col, on its last row), or asks git for it
local function blame_at(win, st, line, row, col)
  local text = st.blame[line]
  if text == nil then
    if not st.pending then
      request_blame(win.file, st, line)
    end
    return
  end
  col = col + 2 + (M.blame_after and M.blame_after(win, line) or 0)
  local room = win.viewport.width - col
  if text and room > 1 then
    if (utf8.len(text) or #text) > room then -- cut with … at the window's edge
      text = text:sub(1, (utf8.offset(text, room) or room) - 1) .. "…"
    end
    define_style(win, STYLE, M.blame_style)
    win:text_pos(STYLE, win.width - win.viewport.width + col, row, text)
  end
end

-- Styles sidebar cells: vis draws the sidebar after WIN_HIGHLIGHT
vis.events.subscribe(vis.events.UI_DRAW, function()
  local display = M.displays[M.display] and M.display or "number"
  for win in vis:windows() do
    local st = signs(win.file)
    local reserved = reserve(win, st) -- takes effect next draw if the line count grew a digit
    local viewport = win.viewport
    local sidebar = win.width - viewport.width
    -- the cursor line, while the blame shows: normal mode in the focused window
    local cursor = M.blame and win.text_pos and win == vis.win and vis.mode == vis.modes.NORMAL and win.selection.line
    if st and sidebar >= reserved then
      local first, last = 0, sidebar - 2 -- the number; the gap is the last cell
      if display == "bar" then
        first, last = sidebar - 1, sidebar - 1
      end
      local rows = { add = {}, change = {}, removed = {} } -- by kind, the rows to color
      local tabwidth = win.options.tabwidth or 8
      local row = 0
      for line = viewport.lines.start, viewport.lines.finish do
        if row >= viewport.height then
          break
        end
        local kind = st.removed[line] and "removed" or st.marks[line]
        if kind then
          table.insert(rows[kind], row)
        end
        local cells = width(st.lines[line] or "", tabwidth)
        if line == cursor then
          blame_at(win, st, line, row + math.floor(cells / viewport.width), cells % viewport.width)
        end
        row = row + 1 + math.floor(cells / viewport.width)
      end
      if sidebar <= 1 then -- no line numbers: no signs
      elseif display == "sign" then -- cell 0 the bar, cell 1 the shade
        local shade = M.shade and ",back:" .. M.shade or ""
        for kind, list in pairs(rows) do
          local color = M.colors[kind]
          if win.text_pos then -- gitsigns.nvim's own glyphs
            paint(win, "fore:" .. color .. shade, list, 0, 0, kind == "removed" and "▁" or "┃")
          elseif kind == "removed" then -- an underlined space, as its ▁
            paint(win, "fore:" .. color .. ",underlined" .. shade, list, 0)
          else
            paint(win, "back:" .. color, list, 0)
          end
          if M.shade then
            paint(win, "back:" .. M.shade, list, 1)
          end
        end
      else
        for kind, list in pairs(rows) do
          paint(win, style_for(M.displays[display], M.colors[kind]), list, first, last)
        end
      end
    end
  end
end)

return M
