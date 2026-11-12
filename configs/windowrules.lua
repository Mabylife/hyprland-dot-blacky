hl.window_rule({
	name = "video-tags",
	match = { class = "^([Mm]pv|vlc)$" },
	tag = "+multimedia_video",

	no_blur = true,
	opacity = 1.0,
})

hl.window_rule({
	name = "settings-tags",
	match = {
		class = "^(nm-applet|nm-connection-editor|blueman-manager|org.gnome.FileRoller|org.gnome.DiskUtility|wihotspot(-gui)?)$",
	},
	tag = "+settings",

	float = true,
})

hl.window_rule({
	name = "viewer-tags",
	match = { class = "^(org.gnome.SystemMonitor|org.gnome.Evince|eog|org.gnome.Loupe)$" },
	tag = "+viewer",
})

hl.window_rule({
	name = "audio-panel-float",
	match = { class = "^(org.pulseaudio.pavucontrol)$" },

	float = true,
	size = "800 450",
})

hl.window_rule({
	name = "center-file",
	match = { title = "^(Save As|Save a File|Pick Files)$" },

	float = true,
	size = "800 450",
	center = true,
})

hl.window_rule({
	name = "float-file",
	match = { initial_title = "^(Open Files)$" },

	float = true,
	size = "800 450",
})

for _, ns in ipairs({ "swaync-control-center", "swaync-notification-window", "waybar" }) do
	hl.layer_rule({
		name = ns .. "-blur",
		match = { namespace = ns },
		blur = true,
		ignore_alpha = 0.5,
	})
end

hl.layer_rule({
	name = "wlogout-blur",
	match = { namespace = "logout_dialog" },
	blur = true,
})

hl.layer_rule({
	name = "wallpaper-picker-blur",
	match = { namespace = "wallpaper-picker" },
	blur = true,
	ignore_alpha = 0.5,
})

-- xwayland popups (login window)
hl.window_rule({
	-- Fix some dragging issues with XWayland
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})
