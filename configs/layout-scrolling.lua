-- 2026-11-27 滾動佈局（Hyprland 內建 scrolling，0.54+；fit_into_view 需 0.56+）
-- 快捷鍵與手勢參考 niri 的預設配置（scrolling 佈局最主流的範本），再避開這台機器既有的 bind。
-- 速查表：~/.config/hypr/KEYBINDS-scrolling.md
-- 完全停用：拿掉 hyprland.lua 裡的 require("configs.layout-scrolling")，佈局就回到 looknfeel.lua 的 dwindle
local mainMod = "SUPER"

-- looknfeel.lua 的 general.layout 仍是 dwindle，這裡覆寫；Super+Shift+T 會在兩者之間切換
local fallback_layout = "dwindle"
local current_layout = "scrolling"

hl.config({
	general = { layout = current_layout },

	scrolling = {
		column_width = 0.5, -- 預設值；15.6 吋筆電一次看兩欄
		explicit_column_widths = "0.333, 0.5, 0.667, 1.0", -- 預設值，Super+- / Super+= 循環
		focus_fit_method = 1, -- 預設 fit：聚焦的欄只捲到剛好完整入畫，不強制置中（同 niri 預設）
		fullscreen_on_one_column = true, -- 只有一個視窗時佔滿，筆電螢幕小所以保留
	},

	-- 偏離預設：全螢幕時 Super+←/→ 仍能捲離，而不是被卡住或跳到另一個螢幕
	binds = { movefocus_cycles_fullscreen = true },
})

-- 偏離 userAnimation.lua：工作區改成上下滑。
-- 跟 niri 一樣「左右 = 視窗帶、上下 = 工作區」，三指手勢與 overview 的直向排列才對得起來
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "wind", style = "slidevert" })

-- 觸控板（niri 配置）：三指左右捲視窗帶、三指上下切工作區；四指上下開關 overview 在 overview.lua
-- 這取代 extras.lua 原本的「三指左右切工作區」
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move" })
hl.gesture({ fingers = 3, direction = "vertical", action = "workspace" })

-- 開啟時的欄寬（class 用 hyprctl clients 確認；Figma 是 Chromium --app 視窗）
hl.window_rule({ name = "scroll-width-kitty", match = { class = "^kitty$" }, scrolling_width = 0.5 })
hl.window_rule({
	name = "scroll-width-wide",
	match = { class = "^(zen|zen-browser|com\\.microsoft\\.VSCode|chrome-www\\.figma\\.com.*)$" },
	scrolling_width = 0.667,
})

-- 有些 bind 在 scrolling 下送 layout message，切回 dwindle 時改用一般 dispatcher，避免變成死鍵
local function per_layout(scrolling_dsp, fallback_dsp)
	return function()
		hl.dispatch(current_layout == "scrolling" and scrolling_dsp or fallback_dsp)
	end
end

-- 聚焦：←/→ 在欄之間（頭尾循環），↑/↓ 在同一欄內（keybinds.lua 原本的 focus u/d 不變）
hl.bind(mainMod .. " + left", per_layout(hl.dsp.layout("focus l"), hl.dsp.focus({ direction = "left" })))
hl.bind(mainMod .. " + right", per_layout(hl.dsp.layout("focus r"), hl.dsp.focus({ direction = "right" })))

-- 移動：Ctrl+←/→ 整欄左右換位（niri 的 move-column）；Ctrl+↑/↓ 仍是欄內上下移動
hl.bind(mainMod .. " + CTRL + left", per_layout(hl.dsp.layout("swapcol l"), hl.dsp.window.move({ direction = "left" })))
hl.bind(mainMod .. " + CTRL + right", per_layout(hl.dsp.layout("swapcol r"), hl.dsp.window.move({ direction = "right" })))

-- 欄寬：Shift+←/→ 微調 5%；- / = 在預設寬度間循環（niri 的 Mod+R 被重啟 blacky 佔走，改用 -/=）
hl.bind(mainMod .. " + SHIFT + left", per_layout(hl.dsp.layout("colresize -0.05"), hl.dsp.window.resize({ x = -50, y = 0, relative = true })), { repeating = true })
hl.bind(mainMod .. " + SHIFT + right", per_layout(hl.dsp.layout("colresize +0.05"), hl.dsp.window.resize({ x = 50, y = 0, relative = true })), { repeating = true })
hl.bind(mainMod .. " + minus", hl.dsp.layout("colresize -conf"))
hl.bind(mainMod .. " + equal", hl.dsp.layout("colresize +conf"))
-- 單欄暫時放到全寬（niri 的 maximize-column；Super+F 是 Figma，所以用 M）
hl.bind(mainMod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized" }))

-- 欄的合併 / 拆分（niri 同位置）：[ / ] 把視窗推進左 / 右欄，或從欄裡推出成新欄
hl.bind(mainMod .. " + bracketleft", hl.dsp.layout("consume_or_expel prev"))
hl.bind(mainMod .. " + bracketright", hl.dsp.layout("consume_or_expel next"))
-- , 併入左邊那欄、. 拆成自己一欄
hl.bind(mainMod .. " + comma", hl.dsp.layout("consume"))
hl.bind(mainMod .. " + period", hl.dsp.layout("expel"))

-- 視圖：X 置中目前欄（niri 用 C，這裡 C 是取色器）；Shift+X 讓目前欄完整入畫
hl.bind(mainMod .. " + X", hl.dsp.layout("center"))
hl.bind(mainMod .. " + SHIFT + X", hl.dsp.layout("fit_into_view"))

-- 滑鼠：Super+滾輪 仍是切工作區（keybinds.lua），Super+Shift+滾輪 捲視窗帶（同 niri）
hl.bind(mainMod .. " + SHIFT + mouse_down", hl.dsp.layout("move +col"))
hl.bind(mainMod .. " + SHIFT + mouse_up", hl.dsp.layout("move -col"))

-- 退回機制：Super+Shift+T 在 scrolling 和 dwindle 間切換（只在這次 session 有效，hyprctl reload 會回到 scrolling；
-- 注意換桌布時 matugen 會觸發 reload）
hl.bind(mainMod .. " + SHIFT + T", function()
	current_layout = current_layout == "scrolling" and fallback_layout or "scrolling"
	hl.config({ general = { layout = current_layout } })
	hl.exec_cmd("notify-send -t 1500 'Hyprland 佈局' '" .. current_layout .. "'")
end)
