-- The status line as rounded pills floating on the editor, like the tmux bar: the mode
-- is a pill colored by mode (as in rime's lualine theme: normal blue, insert green,
-- visual violet, replace red, command yellow, terminal cyan), the rest base02 pills,
-- and no fill behind them

-- The pill caps: the Nerd Font half circles
local CAP_LEFT, CAP_RIGHT = "\u{e0b6}", "\u{e0b4}"

local function load_layout()
  package.loaded["layout"] = nil
  local ok, l = pcall(require, "layout")
  if ok and type(l) == "table" then
    return l
  end
  return { border = "rounded", pills = true, icons = true }
end

-- rime's palette for the colorscheme in use, or the nearest groups under another one
local function pill_colors()
  local name = vim.g.colors_name or ""
  local ok, c = pcall(function()
    return require("rime").colors(name)
  end)
  if ok and name:match("^rime") then
    return {
      modes = { normal = c.blue, insert = c.green, visual = c.violet, replace = c.red, command = c.yellow, terminal = c.cyan },
      on_accent = c.bg_dark,
      fill = c.bg_sel,
      text = c.muted,
      warn = c.yellow,
    }
  end
  local function get(group, key)
    local color = vim.api.nvim_get_hl(0, { name = group, link = false })[key]
    return color and string.format("#%06x", color)
  end
  return {
    modes = {
      normal = get("Function", "fg"),
      insert = get("String", "fg"),
      visual = get("Statement", "fg"),
      replace = get("DiagnosticError", "fg"),
      command = get("WarningMsg", "fg"),
      terminal = get("Special", "fg"),
    },
    on_accent = get("Normal", "bg") or get("StatusLine", "bg"),
    fill = get("CursorLine", "bg"),
    text = get("Comment", "fg"),
    warn = get("WarningMsg", "fg"),
  }
end

-- vim.fn.mode()'s first letter -> the kind of mode, for the mode pill's color
local MODE_KIND = {
  n = "normal",
  i = "insert",
  v = "visual",
  V = "visual",
  ["\22"] = "visual", -- CTRL-V
  s = "visual",
  S = "visual",
  ["\19"] = "visual", -- CTRL-S
  R = "replace",
  c = "command",
  r = "command",
  ["!"] = "command",
  t = "terminal",
}

-- The colors are fixed when this runs, so the ColorScheme autocmd runs it again
local function statusline()
  local p = pill_colors()
  local layout = load_layout()
  local use_pills = layout.pills ~= false
  local use_icons = layout.icons ~= false
  -- nvim lays the line's groups over StatusLine, whose fill would show through them
  local base = vim.api.nvim_get_hl(0, { name = "StatusLine", link = false })
  base.bg = use_pills and nil or p.fill
  vim.api.nvim_set_hl(0, "StatusLine", base)
  local bar = { fg = p.text, bg = use_pills and "NONE" or p.fill }
  local fill = { fg = p.text, bg = p.fill }
  -- Draws nothing: lualine joins two touching pills into one, so this goes between them
  local split = {
    function()
      return ""
    end,
    draw_empty = true,
    padding = 0,
  }
  -- Each component its own pill in rime, or flush on one continuous bar in minimal:
  -- A pill whose component is empty goes away with its caps and space
  local function pills(...)
    local section = use_pills and { split } or {}
    for _, component in ipairs({ ... }) do
      component = type(component) == "table" and component or { component }
      component.color = component.color or fill
      if use_pills then
        component.padding = 0
        component.separator = { left = CAP_LEFT, right = CAP_RIGHT .. " " }
        table.insert(section, component)
        table.insert(section, split)
      else
        component.padding = 1
        component.separator = ""
        table.insert(section, component)
      end
    end
    return section
  end

  return {
    options = {
      theme = { normal = { a = bar, b = bar, c = bar }, inactive = { a = bar, b = bar, c = bar } },
      icons_enabled = use_icons,
      globalstatus = true, -- one statusline across all splits
      -- the pills carry their own caps (pills above), so none between sections
      section_separators = "",
      component_separators = "",
    },
    sections = {
      lualine_a = pills({
        "mode",
        color = function()
          local kind = MODE_KIND[vim.fn.mode():sub(1, 1)] or "normal"
          return { fg = p.on_accent, bg = p.modes[kind] or p.modes.normal, gui = "bold" }
        end,
      }),
      lualine_b = pills("branch", "diff", "diagnostics"),
      lualine_c = pills("filename"),
      lualine_x = pills(
        -- showmode is off, so show macro recording here
        {
          function()
            return "recording @" .. vim.fn.reg_recording()
          end,
          cond = function()
            return vim.fn.reg_recording() ~= ""
          end,
          color = { fg = p.warn, bg = p.fill },
        },
        "filetype"
      ),
      -- trimmed: their padding to a fixed width would sit lopsided in the pill
      lualine_y = pills({ "progress", fmt = vim.trim }),
      lualine_z = pills({ "location", fmt = vim.trim }),
    },
  }
end

return {
  -- Better status line(Lualine)
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local lualine = require("lualine")
      local function apply_layout()
        local l = load_layout()
        vim.opt.winborder = l.border or "rounded"
        lualine.setup(statusline())
      end
      _G.dots_reload_layout = apply_layout
      lualine.setup(statusline())
      -- :colorscheme rime-frost (theme.sh) recolors the pills
      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("pills", { clear = true }),
        callback = function()
          lualine.setup(statusline())
        end,
      })
      vim.api.nvim_create_autocmd({ "RecordingEnter", "RecordingLeave" }, {
        callback = function()
          vim.schedule(lualine.refresh) -- the register is still set during RecordingLeave
        end,
      })
    end,
  },

  -- Render markdown
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = "markdown",
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
      "nvim-tree/nvim-web-devicons",
    },
    opts = {},
  },
}
