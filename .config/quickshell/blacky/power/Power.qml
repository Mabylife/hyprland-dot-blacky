import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.components

// 電源選單（Super+G，取代 wlogout）：從 bar 旁邊滑出的直向卡片，底部和 bar 膠囊對齊。
// - 鎖定、睡眠：點一下就執行
// - 登出、重新開機、關機：要長按（滑鼠按住或按住按鍵）hold 毫秒，列裡的底色會從左邊填滿，放開就取消
// - 鍵盤：↑↓ / j k / Tab 選，Enter 執行（危險動作要按住），每列的字母鍵直接選並執行，Esc 關閉
// - 出現動畫和其他懸浮選單一樣：從 bar 那側滑出 16 並淡入；開在目前聚焦的螢幕
// - dryRun：只印出指令不執行（測試用；環境變數 BLACKY_POWER_DRYRUN=1 也會打開）
PanelWindow {
    id: root

    property bool open: false
    property bool dryRun: Quickshell.env("BLACKY_POWER_DRYRUN") === "1"
    readonly property int hold: 800

    // 鎖定走 loginctl：hypridle 的 lock_cmd 會檢查 hyprlock 是不是已經在跑；登出和 Ctrl+Alt+Del 用同一個 dispatcher
    readonly property var actions: [
        // { key: "l", icon: "\u{F033E}", name: "lock", cmd: ["loginctl", "lock-session"], danger: false },
        { key: "", icon: "\u{F04B2}", name: "sleep", cmd: ["systemctl", "suspend"], danger: false },
        { key: "e", icon: "\u{F0343}", name: "log out", cmd: ["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"], danger: true },
        { key: "r", icon: "\u{F0709}", name: "reboot", cmd: ["systemctl", "reboot"], danger: true },
        { key: "s", icon: "\u{F0425}", name: "power off", cmd: ["systemctl", "poweroff"], danger: true },
    ]
    property int sel: 0
    property int holding: -1          // 正在長按的列；-1 = 沒有
    property real progress: 0         // 長按進度 0–1

    function toggle() { open ? close() : show(); }
    function show() {
        screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
        sel = 0;
        cancel();
        uptime.reload();
        open = true;
    }
    function close() { cancel(); open = false; }

    function run(i) {
        const a = actions[i];
        close();
        if (dryRun) { console.log("power (dry run):", a.cmd.join(" ")); return; }
        // 等收起動畫跑完再執行：鎖定畫面、睡眠之後回來時不會看到選單收到一半
        later.cmd = a.cmd;
        later.restart();
    }
    Timer { id: later; property var cmd: []; interval: Theme.t; onTriggered: Quickshell.execDetached(cmd) }

    // 點一下或按一下：安全的直接執行，危險的開始長按
    function press(i) {
        sel = i;
        if (!actions[i].danger) return run(i);
        holding = i;
        progress = 0;
        fill.restart();
    }
    function release(i) { if (holding === i) cancel(); }
    function cancel() { fill.stop(); holding = -1; progress = 0; }
    // 按鍵對到哪一列。方向鍵、Esc 這類鍵的 text 是空字串，key 留空的列也不能被它們觸發
    function keyIndex(text) {
        if (!text) return -1;
        return actions.findIndex(a => a.key !== "" && a.key === text.toLowerCase());
    }
    NumberAnimation {
        id: fill
        target: root; property: "progress"; from: 0; to: 1; duration: root.hold
        onFinished: if (root.holding >= 0) root.run(root.holding)
    }

    // 開機多久（標題右邊）
    FileView { id: uptime; path: "/proc/uptime" }
    readonly property string up: {
        const s = Math.floor(parseFloat(uptime.text()) || 0), m = Math.floor(s / 60);
        return m >= 60 * 24 ? `${Math.floor(m / 1440)} d ${Math.floor(m / 60) % 24} h` : m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} m` : `${m} m`;
    }

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0

    // 和控制中心（Super+S）一樣：整個螢幕蓋一層 35% 的黑，點卡片以外的地方就關閉
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-power"

    // 同心圓角由外往內：卡片 28、內距 12 → 每一列 16 → 列裡的圖示格（離列邊 6）10
    readonly property real pad: 12
    readonly property real rowR: Theme.inner(card.radius, pad)
    readonly property real iconR: Theme.inner(rowR, 6)

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35 * root.t
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Rectangle {
        id: card
        x: Theme.barW + 14 // 視窗蓋住整個螢幕（含 bar），卡片自己讓開 bar 再隔 14
        width: 248
        height: body.height + 2 * root.pad
        // 底部和 bar 膠囊對齊（膠囊離螢幕邊 14）
        y: root.height - height - 14
        radius: 28
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }

        focus: root.open
        Keys.onPressed: e => {
            if (e.isAutoRepeat) { e.accepted = true; return; }
            const k = e.key;
            if (k === Qt.Key_Escape) root.close();
            else if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab) { root.cancel(); root.sel = (root.sel + 1) % root.actions.length; }
            else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab) { root.cancel(); root.sel = (root.sel + root.actions.length - 1) % root.actions.length; }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.press(root.sel);
            else {
                const i = root.keyIndex(e.text);
                if (i < 0) return;
                root.press(i);
            }
            e.accepted = true;
        }
        Keys.onReleased: e => {
            if (e.isAutoRepeat) return;
            const k = e.key;
            if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.release(root.sel);
            else {
                const i = root.keyIndex(e.text);
                if (i >= 0) root.release(i);
            }
        }

        Column {
            id: body
            x: root.pad
            y: root.pad
            width: card.width - 2 * root.pad
            spacing: 4

            // 標題：文字離卡片邊 18（= 內距 12 ＋ 列裡圖示的 6），和圖示左緣對齊
            Item {
                width: parent.width
                height: hdr.implicitHeight + 12 + Theme.textTop
                Caption { id: hdr; x: 6; y: 6 + Theme.textTop; text: "power" }
                Caption {
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: hdr.verticalCenter }
                    text: "up " + root.up
                    color: Theme.mute
                }
            }

            Repeater {
                model: root.actions
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool picked: root.sel === index
                    readonly property bool held: root.holding === index
                    width: parent.width
                    height: 52
                    radius: root.rowR
                    color: picked ? Theme.s2 : Theme.clear(Theme.s2)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    clip: true

                    // 長按進度：從左邊填滿
                    Rectangle {
                        width: parent.width * (row.held ? root.progress : 0)
                        height: parent.height
                        radius: parent.radius
                        color: Theme.fg
                        opacity: 0.16
                    }

                    Rectangle {
                        id: chip
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 40
                        radius: root.iconR
                        color: row.picked ? Theme.fg : Theme.s2
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Icon { anchors.centerIn: parent; text: row.modelData.icon; color: row.picked ? Theme.ink : Theme.fg }
                    }
                    Text {
                        anchors { left: chip.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        font { family: Theme.ui; pixelSize: 15; weight: Font.Bold }
                        color: Theme.fg
                    }
                    // 右邊：快捷鍵；危險動作選到時改成提示要長按
                    Caption {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        text: row.modelData.key
                        color: Theme.mute
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered && root.holding < 0) root.sel = row.index }
                    MouseArea {
                        anchors.fill: parent
                        onPressed: root.press(row.index)
                        onReleased: root.release(row.index)
                        onCanceled: root.release(row.index)
                    }
                    StateLayer { cursor: false }
                }
            }
        }
    }
}
