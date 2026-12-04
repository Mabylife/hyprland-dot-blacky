pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// 雙螢幕的開關（2026-11-30，取代 HDMI mirror）：
//   外接：接頭上有螢幕就開。2026-12-01 刻意不再依 KVM 狀態停用：原本螢幕（PA249CGV 內建 KVM）切到 Windows 時
//         停用 HDMI，結果 KVM 切回來時這台沒有訊號，螢幕找不到 HDMI 又退回原本的來源，只能手動選 HDMI。
//         代價：在 Windows 時這台的工作區 1–4 留在外接上（那時鍵盤滑鼠也在 Windows，用不到）
//   筆電：開蓋，或沒接外接時開（至少留一個螢幕）
// 結果寫進 $XDG_RUNTIME_DIR/blacky-monitors，再叫 Hyprland 的 monitors_apply()（hypr/configs/monitors.lua）照著套用；
// 重新載入 Hyprland 設定時它也讀這個檔，所以不會被打回兩個都開。
Singleton {
    id: root

    readonly property string ext: Ddc.conn || "HDMI-A-1"
    // 工作區歸屬（和 monitors.lua 的 WS_OWNER 一致）：外接 1–4、筆電 5–10。
    // 兩個螢幕都開著（dual）時，bar 上不屬於該螢幕的工作區會變暗
    function owner(n) { return n <= 4 ? ext : "eDP-1"; }
    readonly property bool dual: Quickshell.screens.length > 1
    property bool connected: false    // ext 接頭上有螢幕（hyprctl monitors all，包含被停用的）
    property string desc: ""          // 它的 EDID 描述：monitors.lua 依型號挑模式（宿舍 PA249CGV、家裡 XG32VC）
    property bool known: false        // 查過一次了
    readonly property bool extOn: connected
    readonly property bool edpOn: !Ddc.lidClosed || !extOn
    readonly property string state: `eDP-1 ${edpOn ? 1 : 0}\n${ext} ${extOn ? 1 : 0} ${desc}\n`

    property string applied: ""
    function apply() {
        // 還沒查過接了什麼就不動：貿然停用可能把正在用的螢幕關掉
        if (!known || state === applied || writer.running) return;
        applied = state;
        writer.command = ["sh", "-c", 'printf %s "$1" > "$XDG_RUNTIME_DIR/blacky-monitors" && hyprctl eval "monitors_apply()" >/dev/null', "sh", state];
        writer.running = true;
    }
    onStateChanged: apply()
    // 寫入途中狀態又變了（例如合蓋時 KVM 剛好切換）：寫完再補一次
    Process { id: writer; onExited: root.apply() }

    // 接了什麼螢幕：啟動時查一次，之後每次插拔（包含自己停用／啟用造成的事件）再查
    Process {
        id: query
        running: true
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const m = JSON.parse(text).find(o => o.name === root.ext);
                    root.connected = !!m;
                    if (m) root.desc = m.description;
                    root.known = true;
                    root.apply();
                } catch (e) {}
            }
        }
    }
    Timer { id: requery; interval: 500; onTriggered: query.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name.startsWith("monitoradded") || e.name.startsWith("monitorremoved")) requery.restart(); }
    }
}
