pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.components

// Source color 選單（取自 wallpaper_picker，改成直向）：收合時貼在選中卡片的色票位置，
// 展開時變成一疊色塊、填滿抽屜寬度。上下鍵選、Enter 套用、Shift+Enter 套用並記住；點色塊也可以套用
Item {
    id: root

    property list<var> colors: []
    property string filename: ""
    property int selectedIndex: 0
    property bool expanded: false
    signal picked(int index)

    // 收合起點（抽屜座標，由外部算好）
    property real collapsedX: 0
    property real collapsedY: 0
    property real collapsedSize: 24
    property real collapsedGap: 8

    property real padding: 24
    property real gap: 12
    property real captionGap: 20
    property real chipRadius: 20
    property real maxChip: 120 // 色塊最高多少；色票少時不會撐成一大片

    // 單一動畫驅動值，0 = 收合、1 = 展開，所有幾何由它內插
    property real t: expanded ? 1 : 0
    Behavior on t { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
    readonly property bool active: t > 0 // 收回途中也算，外部用它決定何時藏起原本的色票
    visible: active
    readonly property int count: colors.length

    readonly property real expandedW: width - 2 * padding
    readonly property real expandedH: count > 0 ? Math.min(maxChip, (height - 2 * padding - caption.height - captionGap - (count - 1) * gap) / count) : 0
    // 整疊色塊＋檔名垂直置中
    readonly property real stackTop: (height - (count * expandedH + (count - 1) * gap + captionGap + caption.height)) / 2

    function lerp(a, b) { return a + (b - a) * t; }
    // 深色底配白字、淺色底配深字
    function labelColor(c) {
        const q = Qt.color(c);
        return (0.299 * q.r + 0.587 * q.g + 0.114 * q.b) > 0.5 ? "#1C1D22" : "#FFFFFF";
    }

    Repeater {
        model: root.colors
        Item {
            id: chip
            required property int index
            required property var modelData
            x: root.lerp(root.collapsedX + index * (root.collapsedSize + root.collapsedGap), root.padding)
            y: root.lerp(root.collapsedY, root.stackTop + index * (root.expandedH + root.gap))
            width: root.lerp(root.collapsedSize, root.expandedW)
            height: root.lerp(root.collapsedSize, root.expandedH)

            Rectangle {
                readonly property real bw: root.lerp(2, 6)
                anchors.fill: parent
                anchors.margins: -bw - root.lerp(1, 0)
                visible: chip.index === root.selectedIndex
                color: "transparent"
                border { width: bw; color: Theme.fg }
                radius: block.radius + bw
                z: -1
            }
            Rectangle {
                id: block
                anchors.fill: parent
                color: chip.modelData
                radius: root.lerp(root.collapsedSize / 2, root.chipRadius)
                Text {
                    anchors.centerIn: parent
                    text: String(chip.modelData).toUpperCase()
                    color: root.labelColor(chip.modelData)
                    font { family: Theme.mono; pixelSize: 15; letterSpacing: 1 }
                    opacity: root.t
                }
                StateLayer { visible: root.expanded; tint: root.labelColor(chip.modelData) }
                TapHandler { enabled: root.expanded; onTapped: root.picked(chip.index) }
            }
        }
    }

    Text {
        id: caption
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.expandedW
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
        y: root.stackTop + root.count * root.expandedH + (root.count - 1) * root.gap + root.captionGap + (1 - root.t) * 12
        text: root.filename
        font { family: Theme.ui; pixelSize: 13 }
        color: Theme.grey
        opacity: root.t
    }
}
