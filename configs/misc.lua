hl.config({
	ecosystem = {
		enforce_permissions = true,
	},

	xwayland = {
		force_zero_scaling = true,
	},

	dwindle = {
		preserve_split = true,
	},

	misc = {
		force_default_wallpaper = 0,
		disable_hyprland_logo = true,
		-- wake the screen from dpms off on any key / mouse input
		key_press_enables_dpms = true,
		mouse_move_enables_dpms = true,
	},

	binds = {
		allow_workspace_cycles = true,
	},

	cursor = {
		no_hardware_cursors = true,
	},
})

hl.permission({ binary = "/usr/(bin|local/bin)/grim", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(bin|local/bin)/hyprlock", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(bin|local/bin)/hyprpicker", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", type = "screencopy", mode = "allow" })
hl.permission({ binary = "/usr/(bin|local/bin)/hyprpm", type = "plugin", mode = "allow" })
-- 2026-11-27 quickshell-overview 的視窗即時預覽需要 screencopy（qs 是 /usr/bin/quickshell 的 symlink）
hl.permission({ binary = "/usr/(bin|local/bin)/quickshell", type = "screencopy", mode = "allow" })

hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", 1)
