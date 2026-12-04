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
Popout {
    id: root

    property string kind: "" // "wifi" | "bt"
    readonly property bool typing: !!picker.ask // 正在輸入密碼：Bar 會讓選單保持開著
    signal touched // 點了選單裡任何東西

    readonly property bool isWifi: kind === "wifi"
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var net: wifi?.networks.values.find(n => n.connected) ?? null
    // 有線：只在插著網路線（或已連線）時出現在 Wi-Fi 上面
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && (d.connected || d.hasLink)) ?? null
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btDevs: Bluetooth.devices.values.filter(d => d.connected)
    readonly property bool on: isWifi ? Networking.wifiEnabled : bt?.enabled ?? false

    // 視窗骨架、位置、動畫在 components/Popout.qml
    name: "statusmenu"
    shown: kind !== ""
    cardWidth: 360
    contentHeight: body.height + 2 * Theme.popPad
    cardRadius: 28 + Theme.popPad // 同心：最下面的清單（圓角 28）＋ 內距 20
    wantsKeyboard: typing // 輸入 Wi-Fi 密碼時才向 Hyprland 要鍵盤

        TapHandler { onTapped: root.touched() }

        Column {
            id: body
            x: Theme.popPad
            y: Theme.popPad
            width: parent.width - 2 * Theme.popPad
            spacing: 14

            // 有線：和下面 Wi-Fi 標題列同一套排法；開關＝連線／中斷這張網卡（中斷後 NM 不會自己重連，要再打開）
            Item {
                visible: root.isWifi && !!root.wired
                width: parent.width
                height: 44
                readonly property bool up: root.wired?.connected ?? false
                Rectangle {
                    id: eBadge
                    width: 44; height: 44; radius: 22
                    color: parent.up ? Theme.fg : Theme.s2
                    Behavior on color { ColorAnimation { duration: Theme.t } }
                    Icon {
                        anchors.centerIn: parent
                        text: "\u{F0200}"
                        font.pixelSize: 23 // 實心方塊比其他開放形狀的圖示看起來小，放大約 1.15 倍
                        color: parent.parent.up ? Theme.ink : Theme.fg
                    }
                }
                Column {
                    anchors { left: eBadge.right; leftMargin: 14; right: eSw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        text: "Ethernet"
                        font { family: Theme.ui; pixelSize: 16; weight: Font.Bold }
                        color: Theme.fg
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        // linkSpeed 是 Mbps；USB 網卡常常回報 0，那就不寫
                        readonly property int mbps: root.wired?.linkSpeed ?? 0
                        text: !parent.parent.up ? "not connected"
                            : "connected" + (mbps >= 1000 ? ` · ${mbps / 1000} Gbps` : mbps > 0 ? ` · ${mbps} Mbps` : "")
                        font { family: Theme.ui; pixelSize: 12 }
                        color: Theme.grey
                    }
                }
                Switch {
                    id: eSw
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    on: parent.up
                    onToggled: {
                        root.touched();
                        const n = root.wired?.network;
                        if (n) { if (n.connected) n.disconnect(); else n.connect(); }
                    }
                }
            }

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
                        text: !root.on ? "" // 關著：開關和圖示已經表示，不寫 off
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
                showWired: false // 上面已有 Ethernet 標題列
                kind: root.visible ? root.kind : ""
                max: 430
                visible: root.on
                onTouched: root.touched()
                onPortalRequested: Quickshell.execDetached(["xdg-open", "http://neverssl.com"])
            }

        }
        // 小開關：開是實心膠囊（fg），關是淡色外框
}
