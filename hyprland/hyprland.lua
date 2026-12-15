-- CachyOS Hyprland Configuration

require("config.variables")
require("config.autostart")
require("config.inputs")
require("config.binds")
require("config.misc")
require("config.monitors")
require("config.windowrules")
require("config.workspaces")

-- Active layout (switched by scripts/layout.sh via ~/.config/hypr/layout.lua)
require("layout")

-- Rime color palette (switched by ~/.config/hypr/scripts/theme.sh)
require("rime-colors")
