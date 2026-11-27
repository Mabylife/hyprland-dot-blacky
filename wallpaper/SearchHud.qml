pragma ComponentBehavior: Bound

import QtQuick
import qs

// 隱藏式搜尋框（取自 wallpaper_picker）：沒打字時不存在，打了才從抽屜頂端浮出。
// 停用／復原的短暫提示也借它顯示
Item {
    id: root

    property string query: ""
    property int matchCount: 0
    property int totalCount: 0
    property string toast: ""

    readonly property bool showToast: toast.length > 0
    readonly property bool shown: query.length > 0 || showToast
    readonly property bool empty: !showToast && query.length > 0 && matchCount === 0

    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20 + (root.shown ? 0 : -8)
        Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        width: Math.min(parent.width - 48, row.implicitWidth + 36)
        height: 40
        radius: 20
        color: Theme.s2
        border { width: 1; color: root.empty ? Theme.red : Theme.s3 }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.showToast ? root.toast : root.query
                textFormat: Text.PlainText
                font { family: Theme.ui; pixelSize: 14 }
                color: Theme.fg
            }
            // 游標：沒有輸入框，閃爍是唯一「正在打字」的訊號
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 16
                visible: !root.showToast
                color: Theme.fg
                SequentialAnimation on opacity {
                    running: root.shown && !root.showToast
                    loops: Animation.Infinite
                    NumberAnimation { to: 0; duration: 500; easing.type: Easing.InOutQuad }
                    NumberAnimation { to: 1; duration: 500; easing.type: Easing.InOutQuad }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.showToast
                text: root.empty ? "no match" : `${root.matchCount} / ${root.totalCount}`
                font { family: Theme.mono; pixelSize: 12 }
                color: root.empty ? Theme.red : Theme.grey
            }
        }
    }
}
