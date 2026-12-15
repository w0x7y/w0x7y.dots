-- Rime Frost (light) palette for Hyprland.
-- ~/.config/hypr/rime-colors.lua links here or to rime-colors-rime.lua.

local blue = "rgb(2e62c0)"
local violet = "rgb(7650c4)"
local red = "rgb(b83d63)"
local bg_sel = "rgb(d2d8e2)"
local bg = "rgb(eef1f5)"
local fg = "rgb(363d4a)"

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
            color = "0x47282e3a",
            color_inactive = "0x29282e3a",
        },
    },
})
