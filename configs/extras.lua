-- 2026-11-27 從試用的 rice（glyph / Caelestia / DMS）挑回來的功能
-- 全部集中在這個檔案：拿掉 hyprland.lua 裡的 require("configs.extras") 就完全停用
-- 滾回：bash ~/glyph-rollback/original-extras-2026-11-27/rollback.sh
local mainMod = "SUPER"
local scripts = os.getenv("HOME") .. "/.config/hypr/scripts"

-- 1. 觸控板手勢：三指左右滑切工作區（input.lua 原本註解掉的 workspace_swipe，新版 Hyprland 改用 hl.gesture）
hl.config({
	gestures = {
		workspace_swipe_distance = 700,
		workspace_swipe_cancel_ratio = 0.15,
		workspace_swipe_min_speed_to_force = 5,
		workspace_swipe_create_new = true,
	},
})
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- 2. 錄影（gpu-screen-recorder，存到 ~/Videos/Recordings）。同一組鍵再按一次就停止並存檔
hl.bind("CTRL + ALT + R", hl.dsp.exec_cmd(scripts .. "/record.sh screen"))
hl.bind(mainMod .. " + ALT + R", hl.dsp.exec_cmd(scripts .. "/record.sh screen sound"))
hl.bind(mainMod .. " + SHIFT + ALT + R", hl.dsp.exec_cmd(scripts .. "/record.sh region"))

-- 3. 截圖後編輯（swappy：可標註、打馬賽克，存檔位置見 ~/.config/swappy/config）
--    原本的 Super+Shift+S（截圖直接存檔＋複製）不變
hl.bind("Print", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | swappy -f -]]))
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd([[grim -g "$(slurp)" - | swappy -f -]]))

-- 4. Scratchpad：隱藏的工作區，隨叫隨到
hl.bind(mainMod .. " + ALT + S", hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mainMod .. " + SHIFT + ALT + S", hl.dsp.window.move({ workspace = "special:scratch" }))
--    Ctrl+Shift+Esc：btop 專用的隱藏工作區，裡面沒有 btop 就開一個
hl.window_rule({ match = { class = "^btop$" }, workspace = "special:sysmon" })
hl.bind("CTRL + SHIFT + Escape", function()
	local empty = true
	for _, ws in ipairs(hl.get_workspaces()) do
		if ws.name == "special:sysmon" and ws.windows > 0 then empty = false end
	end
	hl.dispatch(hl.dsp.workspace.toggle_special("sysmon"))
	if empty then hl.exec_cmd("kitty --class btop -T btop btop") end
end)

-- 5. 夜燈（hyprsunset，排程在 ~/.config/hypr/hyprsunset.conf：20:00 變暖、07:00 恢復）
hl.on("hyprland.start", function()
	hl.exec_cmd("hyprsunset")
end)
--    Super+Alt+N：暫時關掉 / 重新打開夜燈
hl.bind(mainMod .. " + ALT + N", hl.dsp.exec_cmd(scripts .. "/nightlight.sh"))
