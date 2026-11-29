import QtQuick
import Quickshell
import qs
import qs.components

// 月曆：點 bar 的時鐘打開（照 glyph 的 cal/Cal，只取月曆，不要專注計時）。
// 視窗骨架、位置、動畫和其他懸浮選單一樣（components/Popout.qml），卡片中心對齊時鐘。
// 7×6 方格、一週從哪天開始跟系統 locale（和 iOS／macOS 一樣；en_US、zh_TW 都是週日），今天是實心圓；左右鍵、箭頭按鈕或滾輪換月，點月份回到這個月；Esc 收起
Popout {
    id: root

    signal dismiss // Esc
    property int shift: 0 // 離這個月幾個月
    onOpenChanged: if (open) shift = 0

    name: "calendar"
    cardWidth: 360
    contentHeight: body.height + 2 * Theme.popPad
    cardRadius: 22 + Theme.popPad // 同心：右上角的圓鈕（直徑 44）＋ 內距 20
    wantsKeyboard: open // 左右鍵換月、Esc 收起

    SystemClock { id: clock; precision: SystemClock.Hours }
    readonly property var en: Qt.locale("en_US")
    readonly property var month: new Date(clock.date.getFullYear(), clock.date.getMonth() + shift, 1)
    readonly property int first: Qt.locale().firstDayOfWeek // 0＝週日（QML 的 Locale 和 JS 的 getDay 一樣從週日算）
    readonly property int lead: (month.getDay() - first + 7) % 7 // 第一天之前要補幾天上個月

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) root.dismiss();
            else if (e.key === Qt.Key_Left) root.shift--;
            else if (e.key === Qt.Key_Right) root.shift++;
            else return;
            e.accepted = true;
        }
        WheelSteps { onNotch: d => root.shift -= d }
    }

    Column {
        id: body
        x: Theme.popPad
        y: Theme.popPad
        width: parent.width - 2 * Theme.popPad
        spacing: 12

        // 標題列：月份、年份（不是這個月時點了回到今天）；右邊上／下個月
        Item {
            width: parent.width
            height: 44
            Row {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 6 // 和下面日期欄的字對齊
                spacing: 10
                Digits { anchors.verticalCenter: parent.verticalCenter; text: root.en.standaloneMonthName(root.month.getMonth()); font.pixelSize: 26 }
                Caption { id: yr; anchors.verticalCenter: parent.verticalCenter; text: root.month.getFullYear(); px: 14 }
                HoverHandler { cursorShape: root.shift !== 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { onTapped: root.shift = 0 }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Round { icon: "\u{F0141}"; onClicked: root.shift-- }
                Round { icon: "\u{F0142}"; onClicked: root.shift++ }
            }
        }

        Grid {
            id: grid
            width: parent.width
            columns: 7
            readonly property real cell: width / 7
            Repeater {
                model: 7
                Caption {
                    required property int index
                    width: grid.cell
                    height: 28
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.en.dayName((root.first + index) % 7, Locale.NarrowFormat)
                    px: 11
                }
            }
            Repeater {
                model: 42
                Item {
                    id: day
                    required property int index
                    readonly property var d: new Date(root.month.getFullYear(), root.month.getMonth(), index - root.lead + 1)
                    readonly property bool own: d.getMonth() === root.month.getMonth()
                    readonly property bool today: d.toDateString() === clock.date.toDateString()
                    width: grid.cell
                    height: 44
                    Rectangle { anchors.centerIn: parent; visible: day.today; width: 38; height: 38; radius: 19; color: Theme.fg }
                    Text {
                        anchors.centerIn: parent
                        text: day.d.getDate()
                        font { family: Theme.mono; pixelSize: 14; weight: day.today ? Font.Bold : Font.Normal }
                        // 今天反白；其他月份的日子很淡；週末次要色
                        color: day.today ? Theme.ink : !day.own ? Theme.mute : day.d.getDay() % 6 === 0 ? Theme.grey : Theme.fg
                        opacity: day.own || day.today ? 1 : 0.6
                    }
                }
            }
        }
    }

    component Round: Rectangle {
        property string icon
        signal clicked
        width: 44
        height: 44
        radius: 22
        color: Theme.s2
        Icon { anchors.centerIn: parent; text: parent.icon }
        StateLayer {}
        TapHandler { onTapped: parent.clicked() }
    }
}
