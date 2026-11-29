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
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("walker -m clipboard"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd(fileManager .. " ~/Pictures/wallpapers"))
-- Super+S / H / R / W / G 由 blacky 負責，見 blacky.lua

-- Windows Control
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.kill())
hl.bind(mainMod .. " + Space", hl.dsp.window.float({ action = "toggle" }))
-- 2026-11-27 移除 dwindle 專用的 pseudo（Super+P）與 togglesplit（Super+J）：改用 scrolling 佈局，見 layout-scrolling.lua
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen())
-- 雙螢幕：上一個／滾輪都只在目前螢幕的工作區之間切（原本 previous、e±1 會跳到另一個螢幕）
hl.bind(mainMod .. " + Tab", hl.dsp.focus({ workspace = "previous_per_monitor" }))

hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "m+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "m-1" }))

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

-- 2026-11-30 雙螢幕：工作區綁在螢幕上（外接 1–4、筆電 5–10，見 monitors.lua）。切到另一邊的工作區＝焦點跳到
-- 那個螢幕，螢幕不會把別人的工作區拉過來顯示
for i = 1, 10 do
	local key = i % 10 -- 10 對應到鍵盤的 0
	hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
	hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- System Control
hl.bind("CTRL + ALT + Delete", hl.dsp.exit())
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("hyprlock"))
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
