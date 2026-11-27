import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.components

// tray 的懸浮選單（照 Caelestia 的 TrayMenu，外觀照 glyph 的卡片）：從 bar 旁邊滑出，列出 app 自己的選單。
// 有子選單的項目點了往下一層，上面出現「back」。勾選框、單選會畫出狀態。沒有選單的 app 只顯示名字。
// 開關由 Bar 決定（滑過圖示、右鍵釘住）；這裡只負責畫，和告訴 Bar 自己有沒有被滑過。
// 動畫：出現時照 glyph 的電池卡片，從 bar 邊緣往外滑 16 並淡入；在圖示間移動時照 Caelestia，卡片不關，
// 平滑移到新圖示旁（中心對齊圖示）、高度跟著新選單變。為了讓移動順，視窗是 bar 旁一整條透明的長條，
// 卡片在裡面動；只有卡片本身接收滑鼠（mask），其他地方點得穿
PanelWindow {
    id: root

    property SystemTrayItem item: null
    property bool open: false
    property real anchorY: 0 // 圖示中心在螢幕上的 y
    readonly property bool hovered: cardHov.hovered
    signal done // 點了某個項目：收起

    // 子選單的堆疊：[根選單, 子選單, …]
    property var stack: []
    onItemChanged: stack = item?.hasMenu && item.menu ? [item.menu] : []
    readonly property var current: stack.length ? stack[stack.length - 1] : null

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0 && !!item
    onVisibleChanged: if (!visible) stack = item?.hasMenu && item.menu ? [item.menu] : []

    property real left: 0
    anchors { left: true; top: true; bottom: true }
    margins.left: root.left
    mask: Region { item: card }
    // Normal：從 bar 保留的區域之後開始排，left 只要是和 bar 的間距
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-traymenu"
    implicitWidth: card.width + 30
    color: "transparent"

    QsMenuOpener { id: opener; menu: root.current }

    Rectangle {
        id: card
        width: 290
        // 中心對齊圖示，超出螢幕就收回來；換圖示、換選單時位置和高度都滑過去
        readonly property real want: body.height + 28
        height: want
        y: Math.max(14, Math.min(root.anchorY - want / 2, root.height - want - 14))
        Behavior on y { enabled: root.visible; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.visible; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: Theme.corner(24)
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }

        Column {
            id: body
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 2

            // 標題：app 名稱
            Lb {
                width: parent.width
                leftPadding: 10
                bottomPadding: 6
                elide: Text.ElideRight
                text: root.item?.tooltipTitle || root.item?.title || root.item?.id || ""
                color: Theme.fg
            }

            // 子選單時：返回
            Rectangle {
                visible: root.stack.length > 1
                width: parent.width
                height: 36
                radius: 18
                color: backHov.hovered ? Theme.s3 : Theme.s2
                Row {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0141}"; font.pixelSize: 16 }
                    Lb { anchors.verticalCenter: parent.verticalCenter; text: "back"; color: Theme.fg }
                }
                HoverHandler { id: backHov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.stack = root.stack.slice(0, -1) }
            }

            Lb {
                visible: !root.current
                leftPadding: 10
                text: "沒有選單"
            }

            Repeater {
                model: opener.children
                Item {
                    id: row
                    required property QsMenuEntry modelData
                    readonly property var e: modelData
                    width: body.width
                    height: e.isSeparator ? 13 : 38

                    Rectangle {
                        visible: row.e.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 10
                        width: parent.width - 20
                        height: 1
                        color: Theme.s3
                    }

                    Rectangle {
                        visible: !row.e.isSeparator
                        anchors.fill: parent
                        radius: 19
                        color: rowHov.hovered && row.e.enabled ? Theme.s2 : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }

                        // 勾選／單選
                        Rectangle {
                            id: check
                            visible: row.e.buttonType !== QsMenuButtonType.None
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16
                            radius: row.e.buttonType === QsMenuButtonType.RadioButton ? 8 : 5
                            color: row.e.checkState === Qt.Checked ? Theme.fg : "transparent"
                            border { width: 1.5; color: row.e.checkState === Qt.Checked ? Theme.fg : Theme.mute }
                            Icon {
                                anchors.centerIn: parent
                                visible: row.e.checkState === Qt.Checked && row.e.buttonType === QsMenuButtonType.CheckBox
                                text: "\u{F012C}"; font.pixelSize: 12; color: Theme.ink
                            }
                        }
                        IconImage {
                            id: ico
                            visible: row.e.icon !== "" && !check.visible
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 16
                            source: row.e.icon
                            asynchronous: true
                        }
                        Text {
                            anchors {
                                left: parent.left
                                leftMargin: check.visible || ico.visible ? 36 : 12
                                right: arrow.visible ? arrow.left : parent.right
                                rightMargin: 10
                                verticalCenter: parent.verticalCenter
                            }
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: row.e.text.replace(/_(?=\S)/, "") // 選單的加速鍵底線（_File）不顯示
                            font { family: Theme.ui; pixelSize: 13; weight: Font.Bold }
                            color: row.e.enabled ? Theme.fg : Theme.mute
                        }
                        Icon {
                            id: arrow
                            visible: row.e.hasChildren
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: "\u{F0142}"; font.pixelSize: 16
                            color: row.e.enabled ? Theme.fg : Theme.mute
                        }
                    }

                    HoverHandler { id: rowHov; enabled: !row.e.isSeparator; cursorShape: row.e.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                    TapHandler {
                        enabled: !row.e.isSeparator && row.e.enabled
                        onTapped: {
                            if (row.e.hasChildren) root.stack = root.stack.concat([row.e]);
                            else { row.e.triggered(); root.done(); }
                        }
                    }
                }
            }
        }
    }
}
