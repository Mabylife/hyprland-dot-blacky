pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs
import qs.components

// 抽屜裡的一張桌布（取自 wallpaper_picker 的 WallpaperCard，改成直向抽屜用的版面）：
// 左邊縮圖、右邊直排的 matugen 色票，檔名在縮圖下面。選中時加 6 的外框（不放大：放大會推擠旁邊的色票欄）。
// 間距以「最大狀態」算：色票欄固定為選色時最大的寬度（slot），左邊緣、縮圖到色票、色票到右邊緣三段一樣寬（sideInset）。
// 選色（第二層）就在這排色票上進行：色票放大、游標圈住正在選的那個，不另外開面板
Item {
    id: root

    property string filename: ""
    property url fileurl: ""
    property list<var> colors
    property bool isSelected: false
    property int preferredIndex: 0 // 記住的 source color
    property bool picking: false   // 第二層：正在選這張的 source color
    property int pickIndex: 0
    property real topInset: 0      // 上下留給選中放大和外框，避免被 ListView 的 clip 切到
    // 左右內距由卡片自己留：直向 ListView 會覆寫 delegate 的 x，而在 ListView 上加邊距的話，選中放大會被 clip 切到
    property real sideInset: 0
    property real imageWidth: 320
    property real imageHeight: 180
    readonly property real swatchSize: 24
    readonly property real pickScale: 1.25 // 選色時色票放大
    // 色票欄寬＝選色時最大的色票（24×1.25）＋ 兩側圈（間隙 4）；色票在欄內置中
    readonly property real slot: swatchSize * pickScale + 2 * 4
    readonly property bool imageReady: thumbImage.status === Image.Ready
    signal tapped
    signal swatchTapped(int index)

    implicitWidth: imageWidth + sideInset + slot + 2 * sideInset
    implicitHeight: content.height + topInset * 2

    Column {
        id: content
        x: root.sideInset
        y: root.topInset
        spacing: 12

        Row {
            spacing: root.sideInset // 縮圖到色票欄＝左右邊緣的內距

            Item {
                width: root.imageWidth
                height: root.imageHeight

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
                    StateLayer { tint: "white" }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -6
                    visible: root.isSelected
                    color: "transparent"
                    border { width: 6; color: root.picking ? Theme.s3 : Theme.fg } // 選色時焦點移到色票，外框退到背景
                    Behavior on border.color { ColorAnimation { duration: 160 } }
                    radius: cr.radius + border.width // 同心
                    z: -1
                }
                TapHandler { onTapped: root.tapped() }
            }

            // 色票：直排、和縮圖垂直置中
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: root.slot
                spacing: root.picking ? 14 : 10
                Behavior on spacing { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Repeater {
                    model: root.colors
                    Item {
                        id: sw
                        required property color modelData
                        required property int index
                        readonly property bool cursor: root.picking && index === root.pickIndex
                        width: root.slot
                        height: root.swatchSize
                        Rectangle {
                            anchors.centerIn: parent
                            width: root.swatchSize * (root.picking ? root.pickScale : 1)
                            height: width
                            radius: width / 2
                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            color: sw.modelData
                            // 圈：選色時圈住游標所在；平常圈住記住的那個
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -4
                                visible: root.picking ? sw.cursor : sw.index === root.preferredIndex
                                color: "transparent"
                                border { width: root.picking ? 2.5 : 2; color: Theme.fg }
                                radius: width / 2
                            }
                            StateLayer { visible: root.isSelected; tint: "white" }
                            TapHandler { enabled: root.isSelected; onTapped: root.swatchTapped(sw.index) }
                        }
                    }
                }
            }
        }

        Text {
            width: root.imageWidth
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: root.filename.replace(/\.[^.]+$/, "") // 副檔名對選桌布沒幫助，不顯示
            font { family: Theme.ui; pixelSize: 13 }
            color: root.isSelected ? Theme.fg : Theme.grey
        }
    }
}
