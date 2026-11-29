-- 2026-11-27 Workspace overview：quickshell-overview（AUR quickshell-overview-git，模組在 /etc/xdg/quickshell/overview，跟著 paru 更新）
-- 選它而不是 hyprexpo：不是 compositor 外掛，Hyprland 更新不會壞；而且有專門的 scrolling 模式（整條視窗帶縮放進縮圖）
-- 設定：~/.config/quickshell/overview/config.json；配色由 matugen 寫到同資料夾的 Appearance.colors.qml，
-- 模組透過 root 建的 symlink 讀它（~/.config/hypr/system/qs-overview-aur-link.sh），換桌布時 matugen post_hook 會重啟 overview
local mainMod = "SUPER"
local ipc = "qs ipc -c overview call overview "

hl.on("hyprland.start", function()
	hl.exec_cmd("qs -c overview")
end)

-- Super+O 開關（同 niri 的 Mod+O）。Super+Tab 保留給「上一個工作區」，niri 的 Mod+Tab 也是這個功能
-- 開著時：方向鍵 / Tab 選、Enter 跳過去、Esc 取消；滑鼠點縮圖切換（scrolling 模式不支援拖曳視窗）
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd(ipc .. "toggle"))

-- 四指上滑開、下滑關（niri 的觸控板配置）
hl.gesture({ fingers = 4, direction = "up", action = function() hl.exec_cmd(ipc .. "open") end })
hl.gesture({ fingers = 4, direction = "down", action = function() hl.exec_cmd(ipc .. "close") end })

-- 背景模糊（config.json 的 enableBlur = true 時 namespace 是 quickshell:overview-blur）
hl.layer_rule({
	name = "overview-blur",
	match = { namespace = "quickshell:overview-blur" },
	blur = true,
	ignore_alpha = 0.2,
})
