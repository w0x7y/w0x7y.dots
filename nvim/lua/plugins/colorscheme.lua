return {
  "w0x7y/Rime",
  lazy = false,
  priority = 1000,
  config = function()
    -- transparent: no editor background, so the terminal's glass (ghostty's
    -- background-opacity and swayfx blur) shows through
    require("rime").setup({
      transparent = true,
      -- Git signs on a strip one shade lighter than the editor. Set here, not after
      -- :colorscheme, so gitsigns' staged and changedelete signs inherit the strip
      on_highlights = function(h, c)
        h.GitSignsAdd = { fg = c.green, bg = c.bg_alt }
        h.GitSignsChange = { fg = c.blue, bg = c.bg_alt }
        h.GitSignsDelete = { fg = c.red, bg = c.bg_alt }
      end,
    })
    -- Variants: rime, rime-frost, rime-glacier, rime-aurora, rime-abyss.
    -- Start in the desktop's variant: ~/.config/sway/scripts/theme.sh writes
    -- it here (and recolors running nvims itself).
    local variant = "rime"
    local f = io.open(vim.fn.expand("~/.local/state/rime/variant"), "r")
    if f then
      if vim.trim(f:read("*l") or "") == "rime-frost" then variant = "rime-frost" end
      f:close()
    end
    vim.cmd.colorscheme(variant)
  end,
}
