local mainMod = "SUPER"
local terminal = "kitty"
local fileManager = "nautilus"
local menu = "nc -U /run/user/1000/walker/walker.sock"

-- Apps
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SHIFT + Return", hl.dsp.exec_cmd(terminal, { float = true, size = "800 550" }))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("xdg-open 'https://'"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exec_cmd(terminal .. " yazi"))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
-- Figma（Chromium app 視窗，取代 figma-linux；見 ~/figma-perf-report.md）
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("~/.local/bin/figma"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("~/.config/hypr/scripts/wbrestart.sh"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("pkill -SIGUSR1 waybar"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("walker -m clipboard"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("sleep 0.1 && swaync-client -t -sw"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd(fileManager .. " ~/Pictures/wallpapers"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(" qs -n -p ~/Projects/custom_quickshells/wallpaper_picker"))

-- Windows Control
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill())
hl.bind(mainMod .. " + Space", hl.dsp.window.float({ action = "toggle" }))
-- 2026-11-27 移除 dwindle 專用的 pseudo（Super+P）與 togglesplit（Super+J）：改用 scrolling 佈局，見 layout-scrolling.lua
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- 只綁上下：左右的聚焦 / 移動 / 調整寬度由 layout-scrolling.lua 接手（scrolling 下改成以「欄」為單位）
for i = 3, 4 do
	local keys = { "left", "right", "up", "down" }
	local key = keys[i]
	local resizeTable = {
		{ "left", { x = -50, y = 0, relative = true } },
		{ "right", { x = 50, y = 0, relative = true } },
		{ "up", { x = 0, y = -50, relative = true } },
		{ "down", { x = 0, y = 50, relative = true } },
	}

	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ direction = key }))
	hl.bind(mainMod .. " + CTRL + " .. key, hl.dsp.window.move({ direction = key }))

	hl.bind(
		mainMod .. " + SHIFT + " .. resizeTable[i][1],
		hl.dsp.window.resize(resizeTable[i][2]),
		{ repeating = true }
	)
end

for i = 1, 10 do
	local key = i % 10 -- 10 對應到鍵盤的 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- System Control
hl.bind("CTRL + ALT + Delete", hl.dsp.exit())
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("wlogout"))
hl.bind("SHIFT + CTRL + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/audio-toggle.sh"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("~/.config/hypr/scripts/volume.sh --dec"), { locked = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("~/.config/hypr/scripts/volume.sh --inc"), { locked = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("~/.config/hypr/scripts/volume.sh --toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness.sh --inc"), { locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("~/.config/hypr/scripts/brightness.sh --dec"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
