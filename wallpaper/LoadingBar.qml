pragma ComponentBehavior: Bound

import QtQuick
import qs

// 首次打開（或新增桌布後）的處理進度（取自 wallpaper_picker）。全部命中快取時完全不出現
Item {
    id: root

    property real progress: 0 // 0 ~ 1
    property string label: ""
    property bool active: false

    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }

    Column {
        anchors.centerIn: parent
        width: parent.width - 48
        spacing: 20

        Rectangle {
            width: parent.width
            height: 12
            radius: 6
            color: Theme.s3
            Rectangle {
                width: Math.max(parent.height, parent.width * Math.max(0, Math.min(1, root.progress)))
                height: parent.height
                radius: 6
                color: Theme.fg
                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label
            font { family: Theme.ui; pixelSize: 13 }
            color: Theme.grey
        }
    }
}
