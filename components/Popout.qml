import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// bar 旁邊滑出的懸浮選單（tray、Wi-Fi／藍牙、音訊共用的視窗骨架）。
// - 出現：照 glyph 的電池卡片，從 bar 那側滑出 16 並淡入；離 bar 膠囊 14
// - 位置：照 Caelestia，卡片中心對齊滑過的圖示，超出螢幕就收回來；已經開著時換圖示，平滑移過去、高度跟著變
// - 視窗是 bar 旁一整條透明的長條，卡片在裡面動；只有卡片接收滑鼠（mask），其他地方點得穿。
//   不用 PopupWindow：它顯示中不能移動、換內容
// - 需要 Hyprland 規則 hl.layer_rule({ match = { namespace = "blacky-.*" }, no_anim = true })，否則會從螢幕邊緣飛進來
// 用法：Popout { name: "audiomenu"; cardWidth: 360; contentHeight: body.height + 40; cardRadius: 48; Column { id: body ... } }
PanelWindow {
    id: root

    property bool open: false
    property real anchorY: 0           // 要對齊的圖示中心（螢幕座標）
    property bool shown: true          // 額外的顯示條件（例如內容是空的就不顯示）
    property string name: "popout"     // layer namespace：blacky-<name>
    property real cardWidth: 300
    property real contentHeight: 0     // 卡片想要的高度（內容＋內距）；超過螢幕會被限制
    property real cardRadius: 28
    property bool wantsKeyboard: false // 例如輸入 Wi-Fi 密碼時
    readonly property bool hovered: cardHov.hovered
    readonly property alias card: card
    default property alias content: card.data

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0 && shown
    // 完全打開後才讓位置、高度有動畫：打開的那一下直接到位，不從別處飛過來
    readonly property bool settled: open && t === 1

    anchors { left: true; top: true; bottom: true }
    margins.left: 14
    mask: Region { item: card }
    exclusionMode: ExclusionMode.Normal // 從 bar 保留的區域之後開始排
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-" + name
    implicitWidth: cardWidth + 20
    color: "transparent"

    Rectangle {
        id: card
        width: root.cardWidth
        height: Math.min(root.contentHeight, root.height - 28)
        y: Math.max(14, Math.min(root.anchorY - height / 2, root.height - height - 14))
        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: root.cardRadius
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }
    }
}
