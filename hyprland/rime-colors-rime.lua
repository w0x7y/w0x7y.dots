-- Rime (dark) palette for Hyprland.
-- ~/.config/hypr/rime-colors.lua links here or to rime-colors-rime-frost.lua.

local blue = "rgb(7aa4e4)"
local violet = "rgb(bb98d6)"
local red = "rgb(d98a9c)"
local bg_sel = "rgb(3a404b)"
local bg = "rgb(23272e)"
local fg = "rgb(c3ccd9)"

hl.config({
    general = {
        col = {
            active_border = blue,
            inactive_border = bg_sel,
        },
    },
    group = {
        col = {
            border_active = violet,
            border_inactive = bg_sel,
            border_locked_active = red,
            border_locked_inactive = bg_sel,
        },
        groupbar = {
            col = {
                active = violet,
                inactive = bg_sel,
                locked_active = red,
                locked_inactive = bg_sel,
            },
            text_color = bg,
            text_color_inactive = fg,
            text_color_locked_active = bg,
            text_color_locked_inactive = fg,
        },
    },
    decoration = {
        shadow = {
            color = "0x99050609",
            color_inactive = "0x5c050609",
        },
    },
})
