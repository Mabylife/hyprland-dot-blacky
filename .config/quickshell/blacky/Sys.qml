pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs.services

// bar、控制中心、邊緣 OSD 會用到的系統狀態：聲音、亮度、鍵盤配置、錄影、夜燈、飛航、Tailscale、咖啡因。
// 從 glyph 的 Sys.qml 改來：拿掉 Nothing 耳機、VPN、rules.json；錄影和夜燈改用原本 ~/.config/hypr/scripts 的腳本
Singleton {
    id: root

    readonly property string scripts: Quickshell.env("HOME") + "/.config/hypr/scripts"
    function sh(c) { Quickshell.execDetached(["sh", "-c", c]); }

    // ---- 聲音 ----
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var mic: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.mic] }
    readonly property real vol: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property bool micOn: !(mic?.audio?.muted ?? true)
    function setVol(v) {
        if (!sink?.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleMute() { if (sink?.audio) sink.audio.muted = !sink.audio.muted; }
    function toggleMic() { if (mic?.audio) mic.audio.muted = !mic.audio.muted; }
    // 有程式在用麥克風或正在錄影 → bar 上的名字旁會出現紅點
    PwNodeLinkTracker { id: micUse; node: root.mic }
    readonly property bool live: rec || micUse.linkGroups.length > 0

    // ---- 亮度 ----
    // 兩條：筆電（合蓋時藏起來，背光被 lid bind 設成 0）和外接螢幕（DDC，實際有在顯示時才出現）。
    // 外接只能停在 extMarks 的分段點上（滑桿會 snap），筆電背光是無段的
    readonly property real bri: Backlight.value
    readonly property bool hasBri: !!Backlight.dev && !Ddc.lidClosed
    function setBri(v) { Backlight.set(v); }
    readonly property real extBri: Ddc.value
    readonly property bool hasExtBri: Ddc.active
    readonly property var extMarks: Ddc.marks
    function setExtBri(v) { Ddc.set(v); }
    Binding { target: Backlight; property: "steps"; value: Theme.state.briSteps }
    // 雙螢幕的開關由 Displays 依合蓋＋DDC 決定；在這裡引用，讓它跟著 Sys 一起建立（bar 藏起來時也照常運作）
    readonly property bool dual: Displays.dual

    // 記住亮度（Theme.state.briLaptop／briMonitors）。
    // 筆電：開蓋時才記，而且不記 0 和剛好 10（hypridle 調暗的 `brightnessctl -s set 10`）。
    // 0 不記：合蓋也是設 0；而且開蓋時還原成全黑沒有意義，手動拉到 0 再開關蓋子會回到之前記的亮度
    // 等 1 秒再記：拖曳、按鍵連按時不要每一步都寫檔
    Timer {
        id: saveLaptop
        interval: 1000
        onTriggered: {
            const r = Backlight.raw();
            if (!Ddc.lidClosed && r > 0 && r !== 10) Theme.state.briLaptop = Backlight.value;
        }
    }
    Connections {
        target: Backlight
        function onValueChanged() { saveLaptop.restart(); }
    }
    // 外接：顯示中時看到的值都記（包含螢幕自己的按鈕改的）；從不顯示變成顯示（KVM 切回來、螢幕開機）時還原。
    // 每台螢幕各記各的（Ddc.model）。讀值時 value 比 active 先更新，所以切回來那一刻讀到的值（可能是另一台改的）不會被記下來
    function saveMonitor(v) {
        if (!Ddc.model) return;
        const m = Object.assign({}, Theme.state.briMonitors);
        m[Ddc.model] = v;
        Theme.state.briMonitors = m; // 換一個新物件，JsonAdapter 才會寫檔
    }
    Connections {
        target: Ddc
        function onValueChanged() { if (Ddc.active) root.saveMonitor(Ddc.value); }
        function onActiveChanged() {
            if (!Ddc.active || !Ddc.model) return;
            const s = Theme.state.briMonitors[Ddc.model];
            if (s === undefined) root.saveMonitor(Ddc.value);
            else if (Math.abs(s - Ddc.value) > 1e-3) Ddc.set(s);
        }
    }

    // ---- 鍵盤配置 ----
    property string kbd: ""
    Process {
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { onStreamFinished: { try { root.kbd = JSON.parse(this.text).keyboards.find(k => k.main)?.active_keymap ?? ""; } catch (e) {} } }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "activelayout") root.kbd = e.data.slice(e.data.lastIndexOf(",") + 1); }
    }
    readonly property string layout: kbd.slice(0, 2).toLowerCase()

    // ---- 錄影、夜燈、飛航、Tailscale：快捷鍵／指令也能切，所以每 3 秒看一次實際狀態 ----
    property bool rec: false
    property bool ts: false
    property bool night: false
    property bool air: false
    Process {
        id: poll
        command: ["sh", "-c", "pgrep -f '^gpu-screen-recorder' >/dev/null && echo rec; [ -e \"${XDG_STATE_HOME:-$HOME/.local/state}/nightlight-on\" ] && echo night; "
                            + "rfkill -rno SOFT | grep -qv '^blocked' || echo air; tailscale status >/dev/null 2>&1 && echo ts"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.rec = text.includes("rec");
                root.night = text.includes("night");
                root.air = text.includes("air");
                root.ts = text.includes("ts");
            }
        }
    }
    Timer { running: true; repeat: true; interval: 3000; triggeredOnStart: true; onTriggered: poll.running = true }

    // 和快捷鍵 Ctrl+Alt+R 同一支腳本；再按一次就停止
    function toggleRec() { sh(`${scripts}/record.sh screen`); rec = !rec; }
    // 和 Super+Alt+N 同一支腳本
    function toggleNight() { sh(`${scripts}/nightlight.sh`); night = !night; }
    // 不用 sudo：hypr/system/tailscale-setup.sh 把 operator 設成 mabylife
    function toggleTs() { Quickshell.execDetached(["tailscale", ts ? "down" : "up"]); ts = !ts; }
    function toggleAir() { Quickshell.execDetached(["rfkill", air ? "unblock" : "block", "all"]); air = !air; }

    // ---- 藍牙重新打開時，把關之前連著的裝置接回來（BlueZ 自己不會） ----
    readonly property var btOn: Bluetooth.devices.values.filter(d => d.connected).map(d => d.address)
    property var btResume: []
    onBtOnChanged: btKeep.restart()
    Timer { id: btKeep; interval: 500; running: true; onTriggered: if (Bluetooth.defaultAdapter?.enabled && !btResumeT.running) root.btResume = root.btOn }
    Connections {
        target: Bluetooth.defaultAdapter
        function onEnabledChanged() { if (Bluetooth.defaultAdapter.enabled) btResumeT.restart(); else { btKeep.stop(); btResumeT.stop(); } }
    }
    Timer { id: btResumeT; interval: 1500; onTriggered: { for (const d of Bluetooth.devices.values) if (root.btResume.includes(d.address) && !d.connected) d.connect(); } }

    // ---- 咖啡因：不進入閒置（hypridle 不會變暗、上鎖）。抑制器需要一個看不見的視窗 ----
    // 視窗必須真的有 map 上去抑制才會生效：
    //   - 0x0 的 layer surface 不會被 map，所以給 1x1（mask 是空的，不擋滑鼠）
    //   - 不指定 screen 會落在 eDP-1，筆電合蓋被停用時視窗就沒了；明確綁在目前開著的第一個螢幕
    property bool caffeine: false
    IdleInhibitor {
        enabled: root.caffeine
        window: PanelWindow {
            screen: Quickshell.screens[0] ?? null
            anchors.top: true
            anchors.left: true
            implicitWidth: 1
            implicitHeight: 1
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "blacky-caffeine"
            mask: Region {}
        }
    }
}
