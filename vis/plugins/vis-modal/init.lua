-- vis-modal: the status line, colored by mode
-- Local patch: drawn as rounded pills, like the tmux bar
local style = require('plugins/style-compat') -- Local patch: styles on vis after 0.9

local M = {}

-- Local patch: one style, defined again for each run of cells (style_pos copies it)
local MODAL_STYLE = style.id(51)

-- Local patch: no padding, the pill caps round the text off
local MODES = {
	[vis.modes.NORMAL] = 'NORMAL',
	[vis.modes.INSERT] = 'INSERT',
	[vis.modes.VISUAL] = 'VISUAL',
	[vis.modes.REPLACE] = 'REPLACE',
	[vis.modes.VISUAL_LINE] = 'VISUAL_LINE',
	[vis.modes.OPERATOR_PENDING] = 'OPERATOR_PENDING',
}

-- Local patch: REGULAR colors the mode's pill, INVERTED the others
local STYLES = {
	[vis.modes.NORMAL] = {
		REGULAR = 'fore:default,back:yellow',
		INVERTED = 'fore:yellow,back:black',
	},
	[vis.modes.INSERT] = {
		REGULAR = 'fore:default,back:green',
		INVERTED = 'fore:green,back:black',
	},
	[vis.modes.VISUAL] = {
		REGULAR = 'fore:default,back:magenta',
		INVERTED = 'fore:magenta,back:black',
	},
	[vis.modes.REPLACE] = {
		REGULAR = 'fore:default,back:blue',
		INVERTED = 'fore:blue,back:black',
	},
	[vis.modes.VISUAL_LINE] = {
		REGULAR = 'fore:default,back:magenta',
		INVERTED = 'fore:magenta,back:black',
	},
	[vis.modes.OPERATOR_PENDING] = {
		REGULAR = 'fore:default,back:blue',
		INVERTED = 'fore:blue,back:black',
	},
	UNFOCUSED = {
		REGULAR = 'fore:default,back:white',
		INVERTED = 'fore:white,back:black',
	},
}
M.STYLES = STYLES

-- Local patch: pills after the file's (M.left) and before line:col's (M.right), each
-- from a function(win) returning its { text, style } parts. A part without a style
-- takes INVERTED. Left ones get cut to fit
M.left, M.right = {}, {}
-- Local patch: M.name(win) may rename the file, as vis-diredit does
M.name = nil

-- Local patch: the pill caps, the Nerd Font half circles
local CAP_LEFT, CAP_RIGHT = '\u{e0b6}', '\u{e0b4}'

local function width(s)
	return utf8.len(s) or #s
end

local function cut(s, n)
	local stop = utf8.len(s) and utf8.offset(s, n + 1)
	return stop and s:sub(1, stop - 1) or s:sub(1, n)
end

-- The background color in a style
local function back(s)
	return s and s:match('back:([^,]+)')
end

local function text_of(runs)
	local text = {}
	for i, run in ipairs(runs) do
		text[i] = run[1]
	end
	return table.concat(text)
end

-- Local patch: pills like the tmux bar, a space apart on the status line's own
-- background. The mode's first, then the file's and M.left's; M.right's, then line:col's
vis.events.subscribe(vis.events.WIN_STATUS, function(win)
	local focused = win == vis.win
	local colors = focused and STYLES[vis.mode] or STYLES.UNFOCUSED
	local lexers = vis.lexers
	local bar = back(focused and lexers.STYLE_STATUS_FOCUSED or lexers.STYLE_STATUS)

	-- A cap colored like the fill beside it
	local function cap(glyph, part_style)
		local fill = back(part_style or colors.INVERTED)
		if not fill then
			return { ' ' }
		end
		if M.rounded == false then
			return { ' ', 'back:'..fill }
		end
		return { glyph, 'fore:'..fill..(bar and ',back:'..bar or '') }
	end

	-- Adds a pill to runs, a list of { text, style }: a cap, the parts, a cap and a space
	-- When M.rounded == false (minimal), segments sit flush on one continuous bar
	local function pill(runs, parts)
		if M.rounded == false then
			local first_bg = back(parts[1][2] or colors.INVERTED)
			local last_bg = back(parts[#parts][2] or colors.INVERTED)
			runs[#runs + 1] = { ' ', first_bg and ('back:'..first_bg) or colors.INVERTED }
			for _, part in ipairs(parts) do
				runs[#runs + 1] = { part[1], part[2] or colors.INVERTED }
			end
			runs[#runs + 1] = { ' ', last_bg and ('back:'..last_bg) or colors.INVERTED }
			return
		end
		runs[#runs + 1] = cap(CAP_LEFT, parts[1][2])
		for _, part in ipairs(parts) do
			runs[#runs + 1] = { part[1], part[2] or colors.INVERTED }
		end
		runs[#runs + 1] = cap(CAP_RIGHT, parts[#parts][2])
		runs[#runs + 1] = { ' ' }
	end

	local name = (M.name and M.name(win)) or win.file.name or '[NO NAME]'
	local left, right = {}, {}
	pill(left, { { MODES[vis.mode], colors.REGULAR } })
	pill(left, { { name..(win.file.modified and ' *' or '') } })
	for _, fn in ipairs(M.right) do
		local parts = fn(win)
		if parts and #parts > 0 then
			pill(right, parts)
		end
	end
	pill(right, { { win.selection.line..':'..win.selection.col } })

	-- win:status puts at least a space between the sides
	local room = win.width - width(text_of(left)) - width(text_of(right)) - 1
	local pad = M.rounded == false and 2 or 3 -- padding/caps (and trailing gap in rime)
	for _, fn in ipairs(M.left) do
		local parts = fn(win)
		if parts and #parts > 0 then
			local fits, rest = {}, room - pad
			for _, part in ipairs(parts) do
				local text = part[1]
				if width(text) > rest then
					text = rest > 1 and cut(text, rest - 1)..'…' or ''
				end
				if text == '' then break end
				fits[#fits + 1] = { text, part[2] }
				rest = rest - width(text)
			end
			if #fits == 0 then break end
			pill(left, fits)
			room = rest
		end
	end

	local left_text, right_text = text_of(left), text_of(right)
	win:status(left_text, right_text)

	-- Local patch: later vis shares styles between windows, so define this one's
	local function paint(runs, x)
		for _, run in ipairs(runs) do
			local w = width(run[1])
			if run[2] then
				style.define(win, MODAL_STYLE, run[2])
				for i = x, x + w - 1 do
					win:style_pos(MODAL_STYLE, i, win.height - 1)
				end
			end
			x = x + w
		end
	end
	if M.rounded == false then
		style.define(win, MODAL_STYLE, colors.INVERTED)
		for i = 0, win.width - 1 do
			win:style_pos(MODAL_STYLE, i, win.height - 1)
		end
	end
	paint(left, 0)
	-- where win:status put it, also when the sides overflow a narrow window
	paint(right, math.max(width(left_text) + 1, win.width - width(right_text)))
end)

return M
