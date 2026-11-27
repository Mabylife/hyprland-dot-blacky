import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.components

// tray 的懸浮選單。
// 出現動畫照 glyph 的電池卡片：在 bar 膠囊右邊隔 14，從 bar 那側滑出 16 並淡入。
// 位置照 Caelestia：卡片中心對齊滑過的圖示，超出螢幕就收回來。打開的瞬間直接定位，
// 已經開著時換到別的圖示，才平滑移過去、高度跟著變。
// 注意：Hyprland 預設會給新出現的 layer 視窗「從螢幕邊緣滑入」的動畫，要在 Hyprland 設定加
// hl.layer_rule({ match = { namespace = "blacky-.*" }, no_anim = true })，否則看起來像從螢幕左邊飛出來
// 選單內容照 Caelestia 的 TrayMenu：一般字重的項目、整列圓角的滑過底色、淡色的停用項目、上下留白的分隔線、
// 右邊淡色箭頭表示子選單、最下面獨立的「Back」膠囊；換層時縮放加淡入。
// 視窗是 bar 旁一整條透明 layer 長條，卡片在裡面動；只有卡片接收滑鼠（mask）。
// （PopupWindow 顯示中不能移動、換內容，滑到下一個圖示會卡住，所以不用它）
PanelWindow {
    id: root

    property SystemTrayItem item: null
    property bool open: false
    property real anchorY: 0 // 滑過的圖示中心在螢幕上的 y
    readonly property bool hovered: cardHov.hovered
    signal done // 點了某個項目：收起

    // 子選單堆疊：[根選單, 子選單, …]
    property var stack: []
    function reset() { stack = item?.hasMenu && item.menu ? [item.menu] : []; }
    onItemChanged: reset()
    readonly property var current: stack.length ? stack[stack.length - 1] : null
    onCurrentChanged: if (visible) swap.restart()

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0 && !!item
    onVisibleChanged: if (!visible) reset()
    // 完全打開後才讓位置、高度有動畫：打開的那一下直接到位（glyph 的卡片不會從別處飛過來）
    readonly property bool settled: open && t === 1

    anchors { left: true; top: true; bottom: true }
    margins.left: 14 // 和 glyph 電池卡片一樣，離 bar 膠囊 14
    mask: Region { item: card }
    // Normal：從 bar 保留的區域之後開始排
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-traymenu"
    implicitWidth: card.width + 20
    color: "transparent"

    QsMenuOpener { id: opener; menu: root.current }
    readonly property var entries: opener.children.values
    // 有任何項目帶圖示或勾選，就留一欄給它們，所有文字對齊同一條線
    readonly property bool lead: entries.some(e => !e.isSeparator && (e.icon !== "" || e.buttonType !== QsMenuButtonType.None))

    Rectangle {
        id: card
        width: 280
        readonly property real want: body.height + 2 * pad
        readonly property real pad: 12
        height: want
        // 中心對齊圖示；超出螢幕就收回來
        y: Math.max(14, Math.min(root.anchorY - want / 2, root.height - want - 14))
        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: 20 + pad // 同心：最上／最下一列（膠囊，圓角 20）＋ 內距 12
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }

        Column {
            id: body
            x: card.pad
            y: card.pad
            width: parent.width - 2 * card.pad

            // 換層（進子選單、Back）：新的一層從 0.92 縮放淡入（Caelestia 的 StackView 動畫）
            transformOrigin: Item.Top
            ParallelAnimation {
                id: swap
                NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { target: body; property: "scale"; from: 0.92; to: 1; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide }
            }

            // 沒有選單的 app：只顯示名字
            Text {
                visible: !root.current
                width: parent.width
                padding: 10
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.item?.tooltipTitle || root.item?.title || root.item?.id || ""
                font { family: Theme.ui; pixelSize: 14 }
                color: Theme.fg
            }

            Repeater {
                model: opener.children
                Item {
                    id: row
                    required property QsMenuEntry modelData
                    readonly property var e: modelData
                    width: body.width
                    height: e.isSeparator ? 13 : 40

                    // 分隔線：上下各留白，左右內縮
                    Rectangle {
                        visible: row.e.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        x: 14
                        width: parent.width - 28
                        height: 1
                        color: Theme.s3
                    }

                    // 整列：滑過時圓角底色（停用的不會亮）
                    Rectangle {
                        visible: !row.e.isSeparator
                        anchors.fill: parent
                        radius: height / 2
                        color: rowHov.hovered && row.e.enabled ? Theme.s2 : Theme.clear(Theme.s2)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        // 左欄：勾選、單選或項目圖示
                        Item {
                            id: lead
                            visible: root.lead
                            x: 12
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property bool checkable: row.e.buttonType !== QsMenuButtonType.None
                            readonly property bool on: row.e.checkState === Qt.Checked
                            Rectangle {
                                visible: lead.checkable
                                anchors.centerIn: parent
                                width: 16; height: 16
                                radius: row.e.buttonType === QsMenuButtonType.RadioButton ? 8 : 5
                                color: lead.on ? Theme.accent : Theme.clear(Theme.accent)
                                border { width: lead.on ? 0 : 1.5; color: Theme.mute }
                                Icon {
                                    anchors.centerIn: parent
                                    visible: lead.on && row.e.buttonType === QsMenuButtonType.CheckBox
                                    text: "\u{F012C}"; font.pixelSize: 12; color: Theme.on(Theme.accent)
                                }
                                Rectangle {
                                    visible: lead.on && row.e.buttonType === QsMenuButtonType.RadioButton
                                    anchors.centerIn: parent
                                    width: 6; height: 6; radius: 3
                                    color: Theme.on(Theme.accent)
                                }
                            }
                            IconImage {
                                visible: !lead.checkable && row.e.icon !== ""
                                anchors.centerIn: parent
                                implicitSize: 16
                                source: row.e.icon
                                asynchronous: true
                                opacity: row.e.enabled ? 1 : 0.4
                            }
                        }
                        Text {
                            anchors {
                                left: parent.left
                                leftMargin: root.lead ? 42 : 14
                                right: arrow.visible ? arrow.left : parent.right
                                rightMargin: 8
                                verticalCenter: parent.verticalCenter
                            }
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: row.e.text.replace(/_(?=\S)/, "") // 加速鍵底線（_File）不顯示
                            font { family: Theme.ui; pixelSize: 14 }
                            color: row.e.enabled ? Theme.fg : Theme.mute
                        }
                        Icon {
                            id: arrow
                            visible: row.e.hasChildren
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: "\u{F0142}"; font.pixelSize: 18
                            color: Theme.grey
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

            // 子選單：最下面一顆獨立的 Back 膠囊（Caelestia）
            Item {
                visible: root.stack.length > 1
                width: parent.width
                height: 48
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: backRow.width + 28
                    height: 40
                    radius: 20 // 貼左下角：卡片 30 − 內距 10
                    color: Theme.sec
                    opacity: backHov.hovered ? 0.85 : 1
                    Row {
                        id: backRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0141}"; font.pixelSize: 18; color: Theme.onSec }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Back"; font { family: Theme.ui; pixelSize: 14 } color: Theme.onSec }
                    }
                    HoverHandler { id: backHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.stack = root.stack.slice(0, -1) }
                }
            }
        }
    }
}
