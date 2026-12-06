-- Format files with = in normal mode, all at 2 spaces. Only the languages below: vis-format's
-- own defaults (fmt on text files, shfmt, commit messages) stay off

local format = require("plugins/vis-format")
local path = format.with_filename

-- A formatter for the whole file: cmd is a command, or builds one from the window
local function whole(cmd)
  return format.stdio_formatter(cmd, { ranged = false })
end

local clang_format = whole(function(win)
  return "clang-format '--style={BasedOnStyle: LLVM, IndentWidth: 2, TabWidth: 2, UseTab: Never}'"
    .. path(win, " --assume-filename=")
end)
local prettier = whole(function(win)
  return "prettier --tab-width 2" .. path(win, " --stdin-filepath ")
end)
local zig_fmt = whole("zig fmt --stdin")

local formatters = {
  lua = whole(function(win)
    return "stylua --indent-type Spaces --indent-width 2 --search-parent-directories"
      .. path(win, " --stdin-filepath ")
      .. " -"
  end),
  c = clang_format,
  cpp = clang_format,
  python = whole(function(win)
    return "ruff format --force-exclude" .. path(win, " --stdin-filename ") .. " --config indent-width=2 -"
  end),
  rust = whole("rustfmt --emit=stdout --edition=2021 --config tab_spaces=2"),
  csharp = whole(
    "csharpier format --write-stdout --config-path '" .. os.getenv("HOME") .. "/.config/vis/csharpier.json'"
  ),
  -- goimports also fixes imports; gofmt without it
  go = whole(function(win)
    return "command -v goimports >/dev/null && exec goimports" .. path(win, " -srcdir ") .. " || exec gofmt"
  end),
  zig = zig_fmt,
  revo = whole("revo fmt -"),
  -- vis calls .zon and .jsonc files text
  text = {
    pick = function(win)
      local ext = (win.file.name or ""):match("%.(%w+)$")
      return ext == "zon" and zig_fmt or ext == "jsonc" and prettier or nil
    end,
  },
}
for _, syntax in ipairs({ "html", "css", "sass", "javascript", "typescript", "json", "markdown", "yaml" }) do
  formatters[syntax] = prettier
end

for name in pairs(format.formatters) do
  format.formatters[name] = nil
end
for name, formatter in pairs(formatters) do
  format.formatters[name] = formatter
end
format.options.on_save = false
vis:map(vis.modes.NORMAL, "=", format.apply, "Format the current file")
