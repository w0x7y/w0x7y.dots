-- Look and feel. Colors live in ~/.config/hypr/rime-colors.lua (switched by scripts/theme.sh)

hl.config({
	general = {
		gaps_in = 3,
		gaps_out = 6,
		border_size = 2,
		extend_border_grab_area = 10,
	},
	decoration = {
		rounding = 10,
		dim_inactive = false,
		dim_strength = 0.08,
		dim_special = 0.4,
		blur = {
			size = 3,
			passes = 2,
			noise = 0.02,
			brightness = 1.0,
			contrast = 1.0,
			popups = true,
			xray = true,
			special = true,
		},
		shadow = {
			range = 14,
			offset = "0 4",
		},
	},
})

-- Animations, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/

hl.curve("quick", { type = "bezier", points = { {0.15, 0}, {0.1, 1} } })

hl.animation({ leaf = "global",              enabled = true,  speed = 2.2, bezier = "quick" })
hl.animation({ leaf = "windows",             enabled = true,  speed = 2.2, bezier = "quick", style = "popin" })
hl.animation({ leaf = "windowsOut",          enabled = true,  speed = 2.2, bezier = "quick", style = "popin 80%" })
hl.animation({ leaf = "layers",              enabled = true,  speed = 2.2, bezier = "quick" })
hl.animation({ leaf = "fade",                enabled = false })
hl.animation({ leaf = "fadeOut",             enabled = true,  speed = 2.2, bezier = "quick" })
hl.animation({ leaf = "borderangle",         enabled = false })
hl.animation({ leaf = "workspaces",          enabled = true,  speed = 1.5, bezier = "quick", style = "slide" })
hl.animation({ leaf = "specialWorkspaceIn",  enabled = true,  speed = 1.5, bezier = "quick", style = "slidevert" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true,  speed = 1.5, bezier = "quick", style = "slidevert" })

-- VSCodium can't draw a transparent background, so fade the whole window
hl.window_rule({ match = { class = "^(codium|VSCodium)$" }, opacity = "0.62 override" })
