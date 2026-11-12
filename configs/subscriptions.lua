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
		"nm-applet",
		"waybar",
		"blueman-applet",
		-- via systemd, so D-Bus activation doesn't start a second copy
		"systemctl --user start swaync.service",
		"fcitx5",
		"hyprlock",
	}

	local merged = merge_all_arrays(walker, wallpaper, cursor, hypr, other)

	for _, cmd in ipairs(merged) do
		hl.exec_cmd(cmd)
	end
end)

-- latop lid
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd("brightnessctl -d 'intel_backlight' set 0"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("brightnessctl -d 'intel_backlight' set 100%"), { locked = true })
