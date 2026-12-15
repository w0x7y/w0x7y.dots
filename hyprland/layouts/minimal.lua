-- Minimal layout: 0% rounding, tight gaps, 1px border, no blur/shadows/animations

hl.config({
	general = {
		gaps_in = 2,
		gaps_out = 4,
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

-- Slightly less transparent than rime (0.62) in minimal
hl.window_rule({ match = { class = "^(codium|VSCodium)$" }, opacity = "0.92 override" })
