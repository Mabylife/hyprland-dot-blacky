import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.components

// 電池卡片：滑過 bar 的電池圖示時，從 bar 旁邊滑出。電量大字、狀態、電量條，下面是電源模式（power-profiles-daemon）。
// 版型來自 glyph 的電池卡片（這也是其他懸浮選單「從 bar 滑出」動畫的原型）。顯示中不移動，所以這裡用 PopupWindow 就好
PopupWindow {
    id: root

    property Item anchorItem      // bar 的膠囊
    property bool vert: true      // bar 在左邊（直立）
    property var bat              // UPower.displayDevice
    property bool low: false      // 低電量：顯示成紅色
    property bool hot: false      // 游標在電池圖示上（Bar 設定）

    readonly property var profiles: [
        { p: PowerProfile.PowerSaver, name: "saver", icon: "\u{F032A}" },
        { p: PowerProfile.Balanced, name: "balanced", icon: "\u{F05D1}" },
    ].concat(PowerProfiles.hasPerformanceProfile ? [{ p: PowerProfile.Performance, name: "perform", icon: "\u{F04C5}" }] : [])
    readonly property bool powHot: hot || popHov.hovered
    // 卡片位置照滑過的那一格：bar 在左邊時，卡片底部對齊它的底部；顯示中不跳位置
    property point popAt
    function peek(it) { if (!root.visible) popAt = it.mapToItem(root.anchorItem, it.width, it.height); }
    property bool powOpen: false
    property int powPeek: -1
    onPowHotChanged: powHot ? powOpenT.restart() : powCloseT.restart()
    Timer { id: powOpenT; interval: 180; onTriggered: if (root.powHot) root.powOpen = true }
    Timer { id: powCloseT; interval: 300; onTriggered: if (!root.powHot) root.powOpen = false }
    function hm(sec) { const m = Math.round(sec / 60); return m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} m` : `${m} m`; }
    readonly property string batState: root.bat?.state === UPowerDeviceState.Charging
        ? "charging" + (root.bat?.timeToFull ? ` · full in ${hm(root.bat?.timeToFull)}` : "")
        : !UPower.onBattery ? "on ac · full"
        : "on battery" + (root.bat?.timeToEmpty ? ` · ${hm(root.bat?.timeToEmpty)} left` : "")

    property real t: root.powOpen ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0
    // 在 bar 膠囊外側隔 14；bar 在左邊時往上長（底部對齊滑過的那一格），在上方時往下長
    anchor.item: root.anchorItem
    anchor.rect: root.vert ? Qt.rect(root.anchorItem.width + 14, root.popAt.y, 1, 1) : Qt.rect(root.popAt.x, root.anchorItem.height + 14, 1, 1)
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: root.vert ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Left
    implicitWidth: Math.ceil(440 * Theme.s)
    implicitHeight: Math.ceil(card.height * Theme.s)
    color: "transparent"

    DesignScale {
        Rectangle {
            id: card
            width: 440
            height: body.height + 52
            radius: Theme.corner(36)
            color: Theme.s1
            border { width: 1; color: Theme.s2 }
            opacity: root.t
            transform: Translate { x: root.vert ? -16 * (1 - root.t) : 0; y: root.vert ? 0 : -16 * (1 - root.t) }
            HoverHandler { id: popHov }

            Column {
                id: body
                x: 26
                y: 26
                width: parent.width - 52
                spacing: 18

                Row {
                    spacing: 14
                    Digits { text: Math.round((root.bat?.percentage ?? 0) * 100); font.pixelSize: 72 }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Caption { text: "% battery"; color: Theme.fg }
                        Caption { text: root.batState }
                    }
                }
                Segments { width: parent.width; height: 6; n: 24; f: (root.bat?.percentage ?? 0); on: root.low ? Theme.red : Theme.fg }

                Caption { topPadding: 6; text: "power mode" }
                // power-profiles-daemon：省電／平衡／效能（glyph 原本用自己的 rules.json 改 Hyprland 設定，這裡不碰）
                Row {
                    spacing: (body.width - root.profiles.length * 80) / Math.max(1, root.profiles.length - 1)
                    Repeater {
                        model: root.profiles
                        Column {
                            id: mo
                            required property var modelData
                            required property int index
                            readonly property bool on: PowerProfiles.profile === modelData.p
                            spacing: 10
                            Rectangle {
                                width: 80
                                height: 80
                                radius: 40
                                color: mo.on ? Theme.fg : moHov.hovered ? Theme.s3 : Theme.s2
                                Behavior on color { ColorAnimation { duration: Theme.t } }
                                Icon { anchors.centerIn: parent; text: mo.modelData.icon; font.pixelSize: 26; color: mo.on ? Theme.ink : Theme.fg }
                                HoverHandler {
                                    id: moHov
                                    cursorShape: Qt.PointingHandCursor
                                    onHoveredChanged: if (hovered) root.powPeek = mo.index; else if (root.powPeek === mo.index) root.powPeek = -1
                                }
                                TapHandler { onTapped: PowerProfiles.profile = mo.modelData.p }
                            }
                            Caption { anchors.horizontalCenter: parent.horizontalCenter; text: mo.modelData.name; color: mo.on ? Theme.fg : Theme.grey }
                        }
                    }
                }
                // 不加模式說明：圖示＋名稱已經清楚
            }
        }
    }
}
