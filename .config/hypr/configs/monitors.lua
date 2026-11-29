-- 2026-11-30 雙螢幕（原本是 HDMI mirror eDP，筆電永遠開著當唯一的真螢幕）。
-- 擺法：筆電在左、外接在右，上緣對齊；兩個都是 1920x1080@120、scale 1。
-- 筆電刻意不用原生 2880x1620：兩邊解析度、縮放一樣，視窗跨螢幕時大小不變。
--
-- 哪個螢幕開著由 blacky 決定（services/Displays.qml）：
--   外接實際在顯示（DDC 讀得到、輸入來源是這台）→ 開外接；否則停用外接（HDMI 線因為 KVM 一直插著，
--   不停用的話工作區 1–4 會留在看不到的螢幕上）
--   合蓋而且外接開著 → 停用筆電；其他情況筆電一定開著（至少留一個螢幕）
-- blacky 把結果寫進狀態檔再呼叫 monitors_apply()；這裡載入時也讀它，所以重新載入設定不會把停用的螢幕打開。
-- blacky 沒在跑（狀態檔不存在）時兩個都開。

local spec = {
	["eDP-1"] = {
		output = "eDP-1",
		mode = "1920x1080@120.0",
		position = "0x0",
		scale = 1,
		-- 2026-11-29 原本 vrr = 2（全螢幕才開）：這片面板 vrrCapable: no，全螢幕時每一幀都在 log 噴
		-- "No Adaptive sync support for output"，關掉
		vrr = 0,
	},
	["HDMI-A-1"] = {
		output = "HDMI-A-1",
		mode = "1920x1080@120",
		position = "1920x0",
		scale = 1,
		vrr = 0,
	},
}

-- Default Fallback
hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = "1",
})

local stateFile = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/blacky-monitors"

-- 狀態檔一行一個：「eDP-1 0」＝停用。沒寫到的螢幕＝開
local function readState()
	local off = {}
	local f = io.open(stateFile)
	if f then
		for line in f:lines() do
			local name, on = line:match("^(%S+)%s+(%d)$")
			if name then
				off[name] = on == "0"
			end
		end
		f:close()
	end
	return off
end

-- 全域：blacky 用 hyprctl eval "monitors_apply()" 呼叫。每次都送完整規格——只送 disabled 的話，
-- 重新開啟時會用預設的 preferred（筆電會變回 2880x1620）
function monitors_apply()
	local off = readState()
	-- 兩個都停用＝沒有螢幕，不可能是想要的
	if off["eDP-1"] and off["HDMI-A-1"] then
		off["eDP-1"] = false
	end
	for name, s in pairs(spec) do
		local m = {}
		for k, v in pairs(s) do
			m[k] = v
		end
		m.disabled = off[name] or false
		hl.monitor(m)
	end
end
monitors_apply()

-- 工作區：外接 1–4、筆電 5–10。只剩一個螢幕時 Hyprland 會把另一邊的工作區搬過來（規則指定的螢幕不在），
-- 另一個螢幕回來時再搬回去
WS_OWNER = {}
for i = 1, 10 do
	WS_OWNER[i] = i <= 4 and "HDMI-A-1" or "eDP-1"
	hl.workspace_rule({ workspace = tostring(i), monitor = WS_OWNER[i], default = (i == 1 or i == 5) })
end

-- 規則只在建立工作區時看，已經存在的不會自己搬回去：螢幕回來（重新啟用、KVM 切回來）或重新載入設定時，
-- 把工作區搬回各自的螢幕
local function homeWorkspaces()
	local on = {}
	for _, m in ipairs(hl.get_monitors()) do
		if m.enabled then
			on[m.name] = true
		end
	end
	for _, w in ipairs(hl.get_workspaces()) do
		local owner = WS_OWNER[w.id]
		if owner and on[owner] and w.monitor and w.monitor.name ~= owner then
			hl.dispatch(hl.dsp.workspace.move({ workspace = w.id, monitor = owner }))
		end
	end
end
hl.on("monitor.added", homeWorkspaces)
hl.on("config.reloaded", homeWorkspaces)
