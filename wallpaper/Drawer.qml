import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs

// 桌布抽屜：從 bar 右側滑出、和 bar 膠囊一樣高的直向面板（取代原本貼在螢幕底部的 wallpaper_picker）。
// 出現動畫和其他懸浮選單一樣：從 bar 那側滑出 16 並淡入。開在目前聚焦的螢幕。
// 內容在 Browser.qml，打開時才建立、收完才釋放；開著時獨佔鍵盤（打字即搜尋）
PanelWindow {
    id: root

    property bool open: false
    function toggle() {
        if (!open) screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
        open = !open;
    }

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0

    anchors { left: true; top: true; bottom: true }
    // 上下和 bar 膠囊對齊（膠囊離螢幕邊 14），左邊離膠囊 14
    margins { left: 14; top: 14; bottom: 14 }
    exclusionMode: ExclusionMode.Normal // 從 bar 保留的區域之後開始排
    mask: Region { item: panel }
    implicitWidth: panel.width + 20
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-wallpaper"

    ClippingRectangle {
        id: panel
        width: 420 // 縮圖寬 372（16:9）＋ 兩側內距 24
        height: parent.height
        radius: Theme.panelR
        color: Theme.s1
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }

        Loader {
            anchors.fill: parent
            active: root.open || root.t > 0
            focus: true
            sourceComponent: Browser { onCloseRequested: root.open = false }
        }
    }
    // 邊框畫在最上層：ClippingRectangle 的子項目會蓋住它自己的邊框
    Rectangle {
        anchors.fill: panel
        radius: panel.radius
        color: "transparent"
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
    }
}
