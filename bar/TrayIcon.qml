import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs

// tray 的一個圖示（照 Caelestia 的 TrayItem）：左鍵 activate、中鍵 secondaryActivate、右鍵釘住選單、滾輪給 app。
// 滑過會通知 bar 打開懸浮選單。圖示預設染成單色（Theme.state.trayTint），和 bar 其他圖示一致
Item {
    id: root

    required property SystemTrayItem item
    readonly property bool hovered: hov.hovered
    signal menuRequested // 右鍵：選單釘住，不會因為滑開而收起

    // 感應區橫跨 bar 寬（照 Caelestia），圖示 20 置中；滑過有圓角底色
    implicitWidth: 52
    implicitHeight: 40

    // 有些 app 給的是「名字?path=資料夾」，先找圖示主題，找不到才用 app 自己的資料夾（同 Caelestia 的 getTrayIcon）
    readonly property string src: {
        let icon = item.icon;
        if (icon.includes("?path=")) {
            const [name, path] = icon.split("?path=");
            const file = name.slice(name.lastIndexOf("/") + 1);
            const themed = Quickshell.iconPath(file, true);
            icon = themed ? themed : Qt.resolvedUrl(`${path}/${file}`);
        }
        return icon;
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.s2
        opacity: hov.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }
    IconImage {
        id: img
        anchors.centerIn: parent
        implicitSize: 20
        source: root.src
        asynchronous: true
        layer.enabled: Theme.state.trayTint
        layer.effect: MultiEffect {
            colorization: 1
            colorizationColor: hov.hovered ? Theme.fg : Theme.grey
            brightness: 0.4 // 讓深色圖示染色後也夠亮
        }
    }
    // 需要注意（例如新訊息）時右上角亮一個點
    Rectangle {
        visible: root.item.status === Status.NeedsAttention
        anchors { right: img.right; top: img.top; margins: -2 }
        width: 7; height: 7; radius: 3.5
        color: Theme.accent
    }

    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.LeftButton) root.item.activate();
            else if (e.button === Qt.MiddleButton) root.item.secondaryActivate();
            else root.menuRequested();
        }
        onWheel: e => {
            const d = e.angleDelta.y || e.angleDelta.x;
            root.item.scroll(d, e.angleDelta.y === 0);
        }
    }
}
