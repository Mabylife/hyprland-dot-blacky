import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// 螢幕右緣的感應條：游標在右緣停一下，控制中心就探出來（Quick.peek）。寬 2px、只佔下方 80%，
// 不太會碰到右上角和捲軸
PanelWindow {
    id: root

    signal triggered

    visible: Theme.state.quickHover
    anchors { right: true; bottom: true }
    implicitWidth: 2
    implicitHeight: Math.round(screen.height * 0.8)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "blacky-hot"

    HoverHandler { id: hov; onHoveredChanged: hovered ? dwell.restart() : dwell.stop() }
    Timer { id: dwell; interval: 150; onTriggered: if (hov.hovered) root.triggered() }
}
