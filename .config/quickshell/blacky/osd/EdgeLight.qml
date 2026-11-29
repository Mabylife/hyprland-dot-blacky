import QtQuick
import QtQuick.Effects
import qs
import qs.components

// 貼在螢幕邊緣的條：亮起的分段會發光，暗的分段另外畫、不套效果，否則光暈也會包住灰色的部分
Item {
    id: root

    property int n
    property real f
    property bool vertical

    Segments { anchors.fill: parent; n: root.n; vertical: root.vertical; f: 0 }
    Segments {
        anchors.fill: parent
        n: root.n
        vertical: root.vertical
        f: root.f
        off: "transparent"
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.glow
            shadowBlur: 0.7
            blurMax: 20
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
        }
    }
}
