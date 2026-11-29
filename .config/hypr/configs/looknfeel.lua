local colors = require("colors")
hl.config({
	general = {
		gaps_in = 7.5,
		gaps_out = 30,

		-- 2026-11-29 3 → 2：配合 blacky 沒有邊框的面板，邊框退到背景
		border_size = 2,

		col = {
			-- neutral tones only: the dots are B&W
			-- 2026-11-29 焦點靠「亮 vs 幾乎看不到」的對比，不靠粗細：作用中用最亮的 on_surface，
			-- 失焦用 surface_container_high，在近黑底上幾乎融掉（outline 對 outline_variant 太接近，認不出來）
			active_border = colors.on_surface,
			inactive_border = colors.surface_container_high,
		},

		resize_on_border = false,

		allow_tearing = true,

		layout = "dwindle",
	},

	decoration = {
		rounding = 10,

		active_opacity = 1,
		-- 2026-11-29 0.9 → 0.96：blacky 是近黑不透明的 OLED 風，失焦視窗只留一點點透
		inactive_opacity = 0.96,
		-- 2026-11-29 失焦視窗稍微壓暗，OLED 風的焦點提示：作用中的視窗是唯一「亮著」的
		dim_inactive = true,
		dim_strength = 0.15,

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
			-- 2026-11-29 range 12 → 8、alpha 44 → 22：跟著邊框一起調弱
			range = 8,
			render_power = 3,
			-- on_surface with alpha 22 (~13%)
			color = colors.on_surface:gsub("ff%)$", "22)"),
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
