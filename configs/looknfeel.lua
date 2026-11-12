local colors = require("colors")
hl.config({
	general = {
		gaps_in = 7.5,
		gaps_out = 30,

		border_size = 3,

		col = {
			-- neutral tones only: the dots are B&W
			active_border = colors.on_surface_variant,
			inactive_border = colors.outline_variant,
		},

		resize_on_border = false,

		allow_tearing = true,

		layout = "dwindle",
	},

	decoration = {
		rounding = 10,

		active_opacity = 1,
		inactive_opacity = 0.9,

		blur = {
			enabled = true,
			size = 15,
			passes = 3,
			ignore_opacity = true,
			new_optimizations = true,
			special = false,
			popups = true,
			xray = true,

			vibrancy = 0.1696,
		},

		shadow = {
			enabled = true,
			range = 10,
			render_power = 4,
			color = "0xee000000",
			color_inactive = "0xe0000000",
		},

		-- glows inward from the border; active window only
		glow = {
			enabled = true,
			range = 12,
			render_power = 3,
			-- on_surface with alpha 44 (~27%)
			color = colors.on_surface:gsub("ff%)$", "44)"),
			color_inactive = "rgba(00000000)",
		},

		wobble = {
			enabled = true,
			intensity = 0.12,
			stiffness = 260,
			damping = 14,
		},
	},
})
