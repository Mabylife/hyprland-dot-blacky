-- 2026-11-27 blacky（~/.config/quickshell/blacky）取代 waybar 和 swaync
-- bar、tray、Wi-Fi／藍牙／音訊懸浮選單、控制中心、通知、螢幕邊緣 OSD 都由 blacky 負責
-- 滾回：bash ~/glyph-rollback/blacky-2026-11-27/rollback.sh
local mainMod = "SUPER"

hl.on("hyprland.start", function()
	hl.exec_cmd("qs -c blacky")
end)

-- blacky 自己畫出現動畫；不關掉的話 Hyprland 會讓 bar、選單從螢幕邊緣滑進來
hl.layer_rule({ match = { namespace = "blacky-.*" }, no_anim = true })

-- 原本給 waybar / swaync 的鍵，改給 blacky（keybinds.lua 不動，這裡先 unbind 再重綁）
hl.unbind(mainMod .. " + S")
hl.bind(mainMod .. " + S", hl.dsp.global("blacky:quick")) -- 原本：swaync 控制中心 → blacky 控制中心
hl.unbind(mainMod .. " + H")
hl.bind(mainMod .. " + H", hl.dsp.global("blacky:bar")) -- 原本：隱藏 waybar → 顯示／隱藏 blacky bar
hl.unbind(mainMod .. " + R")
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs kill -c blacky; qs -c blacky -d")) -- 原本：重啟 waybar → 重啟 blacky
hl.unbind(mainMod .. " + W")
hl.bind(mainMod .. " + W", hl.dsp.global("blacky:wallpaper")) -- 原本：qs -n -p ~/Projects/custom_quickshells/wallpaper_picker → blacky 的桌布抽屜
