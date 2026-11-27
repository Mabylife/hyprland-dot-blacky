import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Wayland
import qs
import qs.components
import qs.quick

// bar 狀態圖示（Wi-Fi、藍牙）的懸浮選單。內容照 Caelestia 的 Network / Bluetooth popout：
// 標題與開關、清單（點了連線／中斷／配對，加密的新網路會跳出密碼欄）、最下面「設定」按鈕。
// 清單本身沿用 glyph 控制中心的 Picker。位置與動畫和 tray 選單一樣：bar 右邊隔 14、中心對齊圖示、
// 從 bar 那側滑出淡入；開著時換到別的圖示就平滑移過去。
// 輸入 Wi-Fi 密碼時要能打字：那時才向 Hyprland 要鍵盤（OnDemand），選單也不會因為滑開而收起
PanelWindow {
    id: root

    property string kind: "" // "wifi" | "bt"
    property bool open: false
    property real anchorY: 0 // 圖示中心在螢幕上的 y
    readonly property bool hovered: cardHov.hovered
    readonly property bool typing: !!picker.ask // 正在輸入密碼：Bar 會讓選單保持開著
    signal touched // 點了選單裡任何東西

    readonly property bool isWifi: kind === "wifi"
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var net: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btDevs: Bluetooth.devices.values.filter(d => d.connected)
    readonly property bool on: isWifi ? Networking.wifiEnabled : bt?.enabled ?? false

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0 && kind !== ""
    readonly property bool settled: open && t === 1

    anchors { left: true; top: true; bottom: true }
    margins.left: 14
    mask: Region { item: card }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-statusmenu"
    implicitWidth: card.width + 20
    color: "transparent"

    Rectangle {
        id: card
        width: 360
        readonly property real want: body.height + 2 * Theme.popPad
        height: want
        y: Math.max(14, Math.min(root.anchorY - want / 2, root.height - want - 14))
        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: 20 + Theme.popPad // 同心：左下設定按鈕（圓角 20）＋ 內距 20
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }
        TapHandler { onTapped: root.touched() }

        Column {
            id: body
            x: Theme.popPad
            y: Theme.popPad
            width: parent.width - 2 * Theme.popPad
            spacing: 14

            // 標題列：圖示、名稱、目前連著誰；右邊開關（Caelestia 的 Enabled toggle）
            Item {
                width: parent.width
                height: 44
                Rectangle {
                    id: badge
                    width: 44; height: 44; radius: 22
                    color: root.on ? Theme.fg : Theme.s2
                    Behavior on color { ColorAnimation { duration: Theme.t } }
                    Icon {
                        anchors.centerIn: parent
                        text: root.isWifi ? (root.on ? "\u{F05A9}" : "\u{F05AA}") : (root.on ? "\u{F00AF}" : "\u{F00B2}")
                        font.pixelSize: 20
                        color: root.on ? Theme.ink : Theme.fg
                    }
                }
                Column {
                    anchors { left: badge.right; leftMargin: 14; right: sw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        text: root.isWifi ? "Wi-Fi" : "Bluetooth"
                        font { family: Theme.ui; pixelSize: 16; weight: Font.Bold }
                        color: Theme.fg
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: !root.on ? "off"
                            : root.isWifi ? (root.net?.name ?? "not connected")
                            : root.btDevs.length ? root.btDevs.map(d => d.name).join(", ") : "no devices connected"
                        font { family: Theme.ui; pixelSize: 12 }
                        color: Theme.grey
                    }
                }
                Switch {
                    id: sw
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    on: root.on
                    onToggled: {
                        root.touched();
                        if (root.isWifi) Networking.wifiEnabled = !Networking.wifiEnabled;
                        else if (root.bt) root.bt.enabled = !root.bt.enabled;
                    }
                }
            }

            // 藍牙：搜尋開關（Caelestia 的 Discovering）。和上面的 Enabled 同一套開關樣式
            Item {
                visible: !root.isWifi && root.on
                width: parent.width
                height: 36
                Text {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Discovering"
                    font { family: Theme.ui; pixelSize: 14 }
                    color: Theme.fg
                }
                Text {
                    anchors { right: dsw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: root.bt?.discovering ? "looking for new devices" : "off"
                    font { family: Theme.ui; pixelSize: 12 }
                    color: Theme.grey
                }
                Switch {
                    id: dsw
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    on: root.bt?.discovering ?? false
                    onToggled: { root.touched(); if (root.bt) root.bt.discovering = !root.bt.discovering; }
                }
            }

            // 清單：沿用 glyph 控制中心的 Picker。Wi-Fi 開著時自動掃描、標題右邊可立刻 rescan；
            // 藍牙由上面的 Discovering 開關決定要不要搜尋
            Picker {
                id: picker
                width: parent.width
                autoDiscover: false
                kind: root.visible ? root.kind : ""
                max: 430
                visible: root.on
                onTouched: root.touched()
                onPortalRequested: Quickshell.execDetached(["xdg-open", "http://neverssl.com"])
            }

            // 最下面：設定（Caelestia 的 Open settings）
            Rectangle {
                width: setRow.width + 32
                height: 40
                radius: 20
                color: Theme.sec
                opacity: setHov.hovered ? 0.85 : 1
                Row {
                    id: setRow
                    anchors.centerIn: parent
                    spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0493}"; font.pixelSize: 17; color: Theme.onSec }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.isWifi ? "Network settings" : "Bluetooth settings"
                        font { family: Theme.ui; pixelSize: 14 }
                        color: Theme.onSec
                    }
                }
                HoverHandler { id: setHov; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        root.touched();
                        Quickshell.execDetached([root.isWifi ? "nm-connection-editor" : "blueman-manager"]);
                        root.open = false;
                    }
                }
            }
        }
    }

    // 小開關：開是實心膠囊（fg），關是淡色外框
    component Switch: Rectangle {
        id: s
        property bool on
        signal toggled
        width: 52; height: 30; radius: 15
        color: on ? Theme.accent : Theme.clear(Theme.accent)
        border { width: on ? 0 : 1.5; color: Theme.mute }
        Behavior on color { ColorAnimation { duration: Theme.t } }
        Rectangle {
            width: 22; height: 22; radius: 11
            anchors.verticalCenter: parent.verticalCenter
            x: s.on ? parent.width - width - 4 : 4
            color: s.on ? Theme.on(Theme.accent) : Theme.mute
            Behavior on x { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: s.toggled() }
    }
}
