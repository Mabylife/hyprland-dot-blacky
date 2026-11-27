pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs
import qs.components

// 抽屜裡的一張桌布：縮圖、檔名、matugen 色票（取自 wallpaper_picker 的 WallpaperCard，顏色改跟 Theme）。
// 選中時放大 5%、外框 6
Item {
    id: root

    property string filename: ""
    property url fileurl: ""
    property list<var> colors
    property bool isSelected: false
    property int preferredIndex: 0 // 目前記住的 source color 是第幾個
    // 交棒給 SourcePicker 時，這張卡的色票要「瞬間」消失（淡出會和替身重疊成殘影）
    property bool hideSwatches: false
    // 上下留給「選中放大」和外框的空間，避免被 ListView 的 clip 切到
    property real topInset: 0
    // 左右內距由卡片自己留：直向 ListView 會覆寫 delegate 的 x，而在 ListView 上加邊距的話，選中放大會被 clip 切到
    property real sideInset: 0
    property real imageWidth: 352
    property real imageHeight: 198
    readonly property bool imageReady: thumbImage.status === Image.Ready
    signal tapped

    implicitWidth: imageWidth + 2 * sideInset
    implicitHeight: content.height + topInset * 2

    Column {
        id: content
        x: root.sideInset
        y: root.topInset
        spacing: 12

        Item {
            implicitWidth: root.imageWidth
            implicitHeight: root.imageHeight
            scale: root.isSelected ? 1.05 : 1
            Behavior on scale { ScaleAnimator { duration: 200; easing.type: Easing.InOutQuad } }

            ClippingRectangle {
                id: cr
                anchors.fill: parent
                radius: 20
                color: Theme.s2 // 圖還沒載好時先有卡片輪廓
                Image {
                    id: thumbImage
                    anchors.fill: parent
                    source: root.fileurl
                    sourceSize.width: 400
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }
                StateLayer { cursor: true; tint: "white" }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -6
                visible: root.isSelected
                color: "transparent"
                border { width: 6; color: Theme.fg }
                radius: cr.radius + border.width // 同心
                z: -1
            }
            TapHandler { onTapped: root.tapped() }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            // 寬度鎖成縮圖寬並省略中間：長檔名不會把卡片撐寬
            width: root.imageWidth
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: root.filename
            font { family: Theme.ui; pixelSize: 13 }
            color: root.isSelected ? Theme.fg : Theme.grey
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            visible: !root.hideSwatches
            Repeater {
                model: root.colors
                Rectangle {
                    id: dot
                    required property color modelData
                    required property int index
                    color: dot.modelData
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 12
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -3
                        visible: dot.index === root.preferredIndex
                        color: "transparent"
                        border { width: 2; color: Theme.fg }
                        radius: width / 2
                        z: -1
                    }
                }
            }
        }
    }
}
