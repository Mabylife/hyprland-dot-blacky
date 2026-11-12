hl.config({
	animations = { enabled = true },
})

hl.curve("linear", {
	type = "bezier",
	points = { { 0.0, 0.0 }, { 1.0, 1.0 } },
})

hl.curve("wind", {
	type = "bezier",
	points = { { 0.05, 0.9 }, { 0.1, 1.05 } },
})

hl.curve("slow", {
	type = "bezier",
	points = { { 0, 0.85 }, { 0.3, 1 } },
})

hl.curve("overshot", {
	type = "bezier",
	points = { { 0.7, 0.6 }, { 0.1, 1.1 } },
})

hl.curve("bounce", {
	type = "bezier",
	points = { { 1.1, 1.6 }, { 0.1, 0.85 } },
})

hl.animation({
	leaf = "windows",
	enabled = true,
	speed = 5,
	bezier = "bounce",
	style = "popin",
})

hl.animation({
	leaf = "windowsIn",
	enabled = true,
	speed = 5,
	bezier = "slow",
	style = "popin",
})

-- close: shrink and fade share one duration and curve, so the window
-- doesn't linger as a half-transparent block
hl.animation({
	leaf = "windowsOut",
	enabled = true,
	speed = 2,
	bezier = "slow",
	style = "popin 90%",
})

hl.animation({
	leaf = "fadeOut",
	enabled = true,
	speed = 2,
	bezier = "slow",
})

hl.animation({
	leaf = "windowsMove",
	enabled = true,
	speed = 5,
	bezier = "wind",
	style = "slide",
})

hl.animation({
	leaf = "border",
	enabled = true,
	speed = 1,
	bezier = "linear",
})

hl.animation({
	leaf = "fade",
	enabled = true,
	speed = 5,
	bezier = "overshot",
})

hl.animation({
	leaf = "workspaces",
	enabled = true,
	speed = 5,
	bezier = "wind",
})
