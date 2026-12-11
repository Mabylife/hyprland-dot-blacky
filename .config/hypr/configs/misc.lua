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

	render = {
		-- 2026-11-29 預設 1：全螢幕的 app 送 HDR 色彩描述時自動把螢幕切成 HDR。VS Code（Electron，Wayland 原生）
		-- 全螢幕會觸發，eDP-1 是 8-bit SDR 面板 → 反覆 modeset 卡住，並跳
		-- "wide color gamut is enabled but the display is not in 10-bit mode"
		cm_auto_hdr = 0,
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
-- Electron 應用的 Wayland 由 ~/.config/electron-flags.conf 控制（wrapper 讀的 flags 檔）。
-- 之前這裡設的 ELECTRON_OZONE_PLATFORM_HINT 在 electron binary 不存在、完全無效，2026-12-12 移除。
hl.env("MOZ_ENABLE_WAYLAND", 1)
