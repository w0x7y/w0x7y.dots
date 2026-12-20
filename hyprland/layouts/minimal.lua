-- Minimal layout: 0% rounding, tight gaps, 1px border, no blur/shadows/animations

hl.config({
	general = {
		gaps_in = 0,
		gaps_out = 0,
		border_size = 1,
		extend_border_grab_area = 10,
	},
	decoration = {
		rounding = 0,
		dim_inactive = false,
		blur = {
			enabled = false,
		},
		shadow = {
			enabled = false,
		},
	},
	animations = {
		enabled = false,
	},
})

-- VSCodium can't draw a transparent background, so fade the whole window
hl.window_rule({ match = { class = "^(codium|VSCodium)$" }, opacity = "0.92 override" })
