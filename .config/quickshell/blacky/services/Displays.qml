pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// 雙螢幕的開關（2026-11-30，取代 HDMI mirror）：
//   外接：家裡那台（home，經 KVM）DDC 讀得到、輸入來源是這台（Ddc.reachable）就開，否則停用——HDMI 線因為
//         KVM 一直插著，不停用的話工作區 1–4 會留在看不到的螢幕上。
//         其他螢幕（外出接的螢幕、投影機、電視，常常不支援 DDC/CI）一律開著，交給 Hyprland。
//         用 Hyprland 的 EDID 描述認，不用 DDC 的型號：KVM 切走時 DDC 讀不到，但 EDID 描述還在（停用時也在）
//   筆電：開蓋，或外接沒開時開（至少留一個螢幕；合蓋又沒外接時背光是 0，但螢幕要在）
// 結果寫進 $XDG_RUNTIME_DIR/blacky-monitors，再叫 Hyprland 的 monitors_apply()（hypr/configs/monitors.lua）照著套用；
// 重新載入 Hyprland 設定時它也讀這個檔，所以不會被打回兩個都開。
Singleton {
    id: root

    readonly property string ext: Ddc.conn || "HDMI-A-1"
    // 工作區歸屬（和 monitors.lua 的 WS_OWNER 一致）：外接 1–4、筆電 5–10。
    // 兩個螢幕都開著（dual）時，bar 上不屬於該螢幕的工作區會變暗
    function owner(n) { return n <= 4 ? ext : "eDP-1"; }
    readonly property bool dual: Quickshell.screens.length > 1
    readonly property string home: "PA249CGV W4LMSB004714" // 家裡經 KVM 的外接螢幕：型號＋序號
    property bool connected: false    // ext 接頭上有螢幕（hyprctl monitors all，包含被停用的）
    property bool isHome: false
    property bool known: false        // 查過一次了
    readonly property bool extOn: connected && (!isHome || Ddc.reachable)
    readonly property bool edpOn: !Ddc.lidClosed || !extOn
    readonly property string state: `eDP-1 ${edpOn ? 1 : 0}\n${ext} ${extOn ? 1 : 0}\n`

    property string applied: ""
    function apply() {
        // 還沒讀過 DDC、還沒查過接了什麼就不動：貿然停用可能把正在用的螢幕關掉
        if (!Ddc.ready || !known || state === applied || writer.running) return;
        applied = state;
        writer.command = ["sh", "-c", 'printf %s "$1" > "$XDG_RUNTIME_DIR/blacky-monitors" && hyprctl eval "monitors_apply()" >/dev/null', "sh", state];
        writer.running = true;
    }
    onStateChanged: apply()
    Connections {
        target: Ddc
        function onReadyChanged() { root.apply(); }
    }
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
                    root.isHome = !!m && m.description.includes(root.home);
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
