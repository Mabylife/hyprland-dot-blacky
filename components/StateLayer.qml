import QtQuick
import qs

// 滑過／按下的回饋層（Material 的 state layer）：疊在可點的元件上，顏色和元件上的內容同色，
// 滑過 8%、按下 14%。不擋點擊（HoverHandler、PointHandler 都不搶事件），放在元件的最後一個子項目。
// 例：Rectangle { color: on ? Theme.fg : Theme.s2; StateLayer { tint: on ? Theme.ink : Theme.fg } }
Rectangle {
    id: root
    property color tint: Theme.fg
    property bool cursor: true
    readonly property bool hovered: hh.hovered
    readonly property bool pressed: ph.active

    anchors.fill: parent
    radius: parent.radius ?? 0
    color: tint
    opacity: pressed ? 0.14 : hovered ? 0.08 : 0
    Behavior on opacity { NumberAnimation { duration: 120 } }

    HoverHandler { id: hh; cursorShape: root.cursor ? Qt.PointingHandCursor : Qt.ArrowCursor }
    PointHandler { id: ph }
}
