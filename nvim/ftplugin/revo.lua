vim.bo.commentstring = "# %s"
vim.bo.comments = ":#"
vim.bo.softtabstop = 2 -- shiftwidth, tabstop and expandtab come from lua/config/options.lua
-- LSP remains usable while the parser is being installed or rebuilt.
local ok, err = pcall(vim.treesitter.start, 0, "revo")
if not ok then
  vim.notify("Revo highlighting unavailable: " .. tostring(err), vim.log.levels.WARN)
end

-- Revo's grammar has no indents query: indent after a line ending in do, else or an open
-- bracket, and dedent a line starting with end, else or a closing bracket
function _G.revo_indent()
  local prev = vim.fn.prevnonblank(vim.v.lnum - 1)
  if prev == 0 then
    return 0
  end
  local above, line = vim.fn.getline(prev), vim.fn.getline(vim.v.lnum)
  local indent = vim.fn.indent(prev)
  if above:find("[%[{(]%s*$") or above:find("%f[%w]do%s*$") or above:find("%f[%w]else%s*$") then
    indent = indent + vim.fn.shiftwidth()
  end
  if line:find("^%s*[%]})]") or line:find("^%s*end%f[%W]") or line:find("^%s*else%f[%W]") then
    indent = indent - vim.fn.shiftwidth()
  end
  return math.max(indent, 0)
end
vim.bo.indentexpr = "v:lua.revo_indent()"
vim.bo.indentkeys = "0{,0},0),0],!^F,o,O,e,=end,=else"
