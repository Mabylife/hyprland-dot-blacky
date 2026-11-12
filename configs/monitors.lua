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
	vrr = 2,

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
