-- Default Fallback
hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = "1",
})

-- Laptop Monitor
hl.monitor({
	output = "eDP-1",
	mode = "1920x1080@120.0",
	position = "0x0",
	scale = 1,
	-- 2026-11-29 原本 vrr = 2（全螢幕才開）：這片面板 vrrCapable: no，全螢幕時每一幀都在 log 噴
	-- "No Adaptive sync support for output"，關掉
	vrr = 0,

	disabled = false,
})

-- HDMI Monitor
hl.monitor({
	output = "HDMI-A-1",
	mode = "1920x1080@120",
	position = "0x0",
	scale = 1,
	vrr = 0,
	mirror = "eDP-1",

	disabled = false,
})
