pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// 外接螢幕的 DDC/CI 亮度（ddcutil），以及筆電的合蓋狀態。
// HDMI 線一直插著（KVM），所以「有接」不等於「有在顯示」：active 要 DDC 讀得到、螢幕電源是 On、
// 而且螢幕目前的輸入來源是這台接的那種接頭（HDMI-A 接頭 → HDMI-1/2）。控制中心只在 active 時顯示外接的亮度條。
// DDC 不是無段的：每次寫入都是一次 I²C 交易，拖曳時連續寫會塞車、螢幕跟不上，所以只給 marks 這幾個分段點，
// 滑桿 snap 到點上；寫入在途中時只記下最後一個值，結束後再補送，不會排隊。
// --bus 指定匯流排加 --skip-ddc-checks：一次讀寫約 60ms；不指定的話 ddcutil 每次都重新偵測，要 1.6 秒
Singleton {
    id: root

    property bool lidClosed: false
    property string bus: ""          // i2c 匯流排編號；空的＝沒有支援 DDC 的螢幕
    property int max: 0
    property real value: 0            // 0…1
    property string conn: ""          // DRM 接頭，例如 HDMI-A-1
    property int input: -1            // VCP 60：目前的輸入來源
    property bool on: false           // VCP D6：電源模式 0x01 = On
    readonly property bool present: !!bus && max > 0
    // MCCS 的輸入來源代碼：0x0f/0x10 = DP-1/2，0x11/0x12 = HDMI-1/2；其他接頭不檢查
    readonly property var inputs: conn.startsWith("HDMI") ? [0x11, 0x12] : conn.startsWith("DP") ? [0x0f, 0x10] : []
    readonly property bool active: present && on && (!inputs.length || inputs.includes(input))
    // 給 Displays 決定要不要開外接：DDC 有回應、輸入來源對就算，不看電源狀態——外接被停用（沒訊號）時
    // 螢幕可能進待機，看電源的話 KVM 切回來後永遠開不回來。連續兩次讀不到才算切走，偶爾一次 I²C 失敗不算
    property bool reachable: false
    property bool ready: false        // 讀過一次了（之前不知道外接在不在，Displays 不動螢幕）
    property int misses: 0
    property bool watch: false        // 控制中心開著：輪詢快一點，KVM 切換後亮度條馬上出現／消失
    readonly property int segs: 4     // 分段數：0、25、50、75、100%，以螢幕回報的最大值換算成原始數值
    readonly property var marks: present ? Array.from({ length: segs + 1 }, (_, i) => Math.round(max * i / segs) / max) : []

    function set(v) {
        if (!present) return;
        const raw = Math.round(Math.max(0, Math.min(1, v)) * max);
        value = raw / max;
        pending = raw;
        if (!writer.running) flush();
    }
    // 按鍵：往上／往下跳到下一個分段點（數值可能被螢幕自己的按鈕改到兩點之間，所以不用索引 ±1）
    function step(d) {
        if (!present) return;
        const e = 1e-3;
        const next = d > 0 ? marks.find(m => m > value + e) : marks.slice().reverse().find(m => m < value - e);
        if (next !== undefined) set(next);
    }

    property int pending: -1
    function flush() {
        if (pending < 0) return;
        writer.command = ["ddcutil", "--bus", bus, "--skip-ddc-checks", "--noverify", "setvcp", "10", String(pending)];
        pending = -1;
        writer.running = true;
    }
    Process { id: writer; onExited: root.flush() }

    // 偵測：第一個有效的 Display（筆電面板是 "Invalid display"，不支援 DDC）
    function detect() { detector.running = true; }
    Process {
        id: detector
        command: ["ddcutil", "detect", "--terse"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/^Display \d+\s*\n\s*I2C bus:\s*\/dev\/i2c-(\d+)\s*\n\s*DRM connector:\s*card\d+-(\S+)/m);
                root.bus = m ? m[1] : "";
                root.conn = m ? m[2] : "";
                if (root.bus) root.read();
                else { root.max = 0; root.on = false; root.reachable = false; root.ready = true; }
            }
        }
    }
    // 一次讀三個（約 60ms）。--brief 的格式：VCP 10 C 目前 最大／VCP 60 SNC x11／VCP D6 SNC x01（值在第 4 欄）。
    // 讀不到（螢幕關機、KVM 切走後 DDC 不通）→ 沒有 VCP 行 → on = false
    function read() { if (bus && !reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["ddcutil", "--bus", root.bus, "--skip-ddc-checks", "getvcp", "10", "60", "d6", "--brief"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = {};
                for (const l of text.split("\n")) {
                    const f = l.trim().split(/\s+/);
                    if (f[0] === "VCP") v[f[1].toUpperCase()] = f;
                }
                const b = v["10"], cur = b ? parseInt(b[3]) : NaN, mx = b ? parseInt(b[4]) : 0;
                if (mx > 0) {
                    root.max = mx;
                    if (!writer.running && root.pending < 0 && !isNaN(cur)) root.value = cur / mx;
                }
                root.input = v["60"] ? parseInt(v["60"][3].replace(/^x/, ""), 16) : -1;
                root.on = !!v["D6"] && parseInt(v["D6"][3].replace(/^x/, ""), 16) === 1;
                if (v["60"] && (!root.inputs.length || root.inputs.includes(root.input))) {
                    root.misses = 0;
                    root.reachable = true;
                } else if (++root.misses >= 2) root.reachable = false;
                root.ready = true;
            }
        }
    }
    // 輪詢：控制中心開著 2 秒，關著 4 秒——KVM 切換後要靠這個開關螢幕，不能太慢（ddcutil 一次 60ms，不貴）。
    // 沒偵測到 DDC 螢幕時每 10 秒重新偵測（開機時 i2c 可能還沒好）
    Timer { running: !!root.bus; repeat: true; interval: root.watch ? 2000 : 4000; onTriggered: root.read() }
    Timer { running: !root.bus; repeat: true; interval: 10000; onTriggered: root.detect() }
    onWatchChanged: if (watch) read()
    Component.onCompleted: detect()
    // 熱插拔（KVM 切換、螢幕開關）：等螢幕的 DDC 準備好再偵測
    Timer { id: redetect; interval: 2000; onTriggered: root.detect() }
    Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name.startsWith("monitoradded") || e.name.startsWith("monitorremoved")) redetect.restart(); }
    }

    // 合蓋狀態：logind 的 LidClosed（emits-change），不用輪詢 /proc/acpi
    Process {
        running: true
        command: ["busctl", "get-property", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "LidClosed"]
        stdout: StdioCollector { onStreamFinished: root.lidClosed = text.trim() === "b true" }
    }
    Process {
        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1", "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: l => {
                const m = l.match(/'LidClosed': <(true|false)>/);
                if (!m) return;
                root.lidClosed = m[1] === "true";
                root.read();
            }
        }
    }
}
