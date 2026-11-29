pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// 螢幕亮度（做法同 Caelestia）：不寫死裝置，用 brightnessctl 預設的那個（第一個 backlight）。
// 數值讀 sysfs：檔案本身不會觸發 inotify，但寫入亮度會送 uevent change，所以等 udev 通知，不用輪詢。
// 沒有背光（桌機）時 dev 是空的、value 為 0。外接螢幕的 DDC 亮度在 Ddc.qml
Singleton {
    id: root

    property string dev: ""       // /sys/class/backlight/<名稱>
    property real value: 0        // 0…1
    property int steps: 20        // 按鍵調整的分格數（Sys 從設定帶入）
    signal moved()                // 每次 uevent 都送（就算數值沒變，例如已經最亮還按），給 OSD 用

    // 目前的原始值（0…max_brightness），給 Sys 判斷要不要記住
    function raw() { return Math.round(value * (parseInt(max.text()) || 0)); }
    function read() {
        cur.reload();
        const v = parseInt(cur.text());
        if (!isNaN(v)) value = v / (parseInt(max.text()) || 1);
    }
    // value 立刻更新，不等 brightnessctl 和 uevent；自己的寫入還在途中時不讀那些 uevent，之後再對齊
    // 用原始數值而不是百分比：四捨五入到 % 會打亂 step() 的分格（81% → 往上 → 99，而不是 100）
    // 刻意可以拉到 0（背光全關）：要調回來用滑桿或亮度鍵（brightness.sh 從 0 加一格是 10%）
    function set(v) {
        const m = parseInt(max.text()) || 0;
        if (!m) return;
        const raw = Math.round(Math.max(0, Math.min(1, v)) * m);
        value = raw / m;
        sync.restart();
        Quickshell.execDetached(["brightnessctl", "-q", "-d", dev.slice(dev.lastIndexOf("/") + 1), "set", String(raw)]);
    }
    // 按鍵：steps 格，按四次方根分佈（20 格約等於 brightnessctl -e4 5%），低亮度時分得更細。從最近的格子
    // 起算而不是從 value：否則小數誤差會累積（往上停在 399998 而不是 400000）
    function step(d) {
        set(Math.pow(Math.max(0, Math.min(steps, Math.round(Math.pow(value, 0.25) * steps) + d)) / steps, 4));
        moved();
    }
    Timer { id: sync; interval: 300; onTriggered: root.read() }
    GlobalShortcut { appid: "shell"; name: "briUp"; description: "brightness +"; onPressed: root.step(1) }
    GlobalShortcut { appid: "shell"; name: "briDown"; description: "brightness −"; onPressed: root.step(-1) }

    FileView { id: cur; path: root.dev ? root.dev + "/brightness" : ""; blockAllReads: true; printErrors: false }
    FileView { id: max; path: root.dev ? root.dev + "/max_brightness" : ""; blockLoading: true; printErrors: false }

    // brightnessctl -m 的格式：名稱,類別,目前,百分比,最大
    Process {
        running: true
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim().split(",")[0];
                if (!name) return;
                root.dev = "/sys/class/backlight/" + name;
                root.read();
            }
        }
    }
    Process {
        running: !!root.dev
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser { onRead: l => { if (l.includes(" change ")) { if (!sync.running) root.read(); root.moved(); } } }
    }
}
