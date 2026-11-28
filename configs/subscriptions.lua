-- Tool Function
local function merge_all_arrays(...)
	local result = {}
	local args = { ... }

	for i = 1, #args do
		local current_table = args[i]
		for j = 1, #current_table do
			table.insert(result, current_table[j])
		end
	end

	return result
end

-- Autostart
hl.on("hyprland.start", function()
	-- elephant.service is enabled in systemd, it starts by itself
	local walker = {
		"walker --gapplication-service",
	}

	local wallpaper = {
		"awww-daemon",
		"awww img ~/.config/hypr/current_wallpaper",
	}

	local cursor = {
		"gsettings set org.gnome.desktop.interface cursor-theme Bibata-Modern-Ice",
		"gsettings set org.gnome.desktop.interface cursor-size 24",
		"hyprctl setcursor Bibata-Modern-Ice 24",
	}

	local hypr = {
		"hypridle",
		"systemctl --user start plasma-polkit-agent.service",
	}

	local other = {
		-- nm-applet / blueman-applet 保留：它們是 Wi-Fi 密碼與藍牙配對的代理，圖示會出現在 blacky 的 tray
		"nm-applet",
		"blueman-applet",
		-- 2026-11-27 waybar 和 swaync 改由 blacky 取代（configs/blacky.lua 啟動）
		-- "waybar",
		-- "systemctl --user start swaync.service",
		"fcitx5",
		"hyprlock",
		"clip-bridge", -- replaces wl-paste --watch cliphist store; forwards to cliphist
	}

	-- hl.env 只會給 Hyprland 自己啟動的程式，不會進 systemd user 環境。
	-- elephant（Walker 實際負責開 app 的後端）是 systemd service，所以從 Walker 開的程式原本拿不到這些變數
	-- （例如 Electron app 因為沒有 ELECTRON_OZONE_PLATFORM_HINT 而跑在 XWayland 上，2026-11-27 Figma 排查時發現）。
	-- 這裡把 misc.lua 的 hl.env 變數匯入 systemd / D-Bus 啟動環境，再重啟 elephant 讓它拿到新環境；
	-- 用 && 串起來是因為 exec_cmd 是非同步的，必須先匯入再重啟。misc.lua 增減 hl.env 時，這份清單要一起改。
	local session_env = {
		"dbus-update-activation-environment --systemd"
			.. " ELECTRON_OZONE_PLATFORM_HINT MOZ_ENABLE_WAYLAND"
			.. " XCURSOR_THEME XCURSOR_SIZE HYPRCURSOR_THEME HYPRCURSOR_SIZE"
			.. " && systemctl --user restart elephant.service",
	}

	local merged = merge_all_arrays(session_env, walker, wallpaper, cursor, hypr, other)

	for _, cmd in ipairs(merged) do
		hl.exec_cmd(cmd)
	end
end)

-- latop lid
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("brightnessctl -d 'intel_backlight' set 0"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("brightnessctl -d 'intel_backlight' set 100%"), { locked = true })
