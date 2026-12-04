import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// blacky 的 bar：左側直立膠囊（版型來自 glyph）。最上面是名字（點了開作品集，和 waybar 的 custom/logo 一樣），
// 錄影或有程式在用麥克風時名字旁亮紅點。工作區照 waybar：目前的是實心膠囊、空的很淡。中間是 12 小時制時鐘，
// 最下面是狀態圖示（點了開控制中心），滑過電池會滑出電量與電源模式卡片
PanelWindow {
    id: root

    signal trayClicked

    readonly property bool vert: Theme.state.barAt !== "top" // top 以外（包括不認得的值）都放左邊
    anchors {
        left: true
        right: !vert
        top: true
        bottom: vert
    }
    implicitWidth: Theme.barW  // 在左邊時的寬度
    implicitHeight: Math.ceil(78 * Theme.s) // 在上方時的高度
    color: "transparent"
    WlrLayershell.namespace: overlay ? "blacky-bar-overlay" : "blacky-bar"

    // overlay：overview 開著時疊在它上面的純顯示副本（shell.qml 建立）。
    // Hyprland 同一層裡是「後出現的在上面」，layer_rule 的 order 只管 exclusive zone 排列、不管上下，
    // 所以要等 overview 出現後再顯示一份在 Overlay 層。不佔 exclusive zone（本體已經佔了），
    // 滑鼠全部穿透給 overview（點了等於點 overview 背景），選單、電池卡片也就不會在副本上打開
    property bool overlay: false
    WlrLayershell.layer: overlay ? WlrLayer.Overlay : WlrLayer.Top
    exclusionMode: overlay ? ExclusionMode.Ignore : ExclusionMode.Auto
    mask: overlay ? noInput : null
    Region {
        id: noInput
    }

    // 這個螢幕目前的工作區（雙螢幕時每條 bar 各自標自己的）
    readonly property var mon: Hyprland.monitorFor(root.screen)
    readonly property int active: mon?.activeWorkspace?.id ?? Hyprland.focusedWorkspace?.id ?? 0
    // 固定顯示 1–10（2026-11-30 雙螢幕：外接 1–4、筆電 5–10，兩邊都看得到全部，另一邊的變暗）
    readonly property int count: 10
    readonly property var top: ToplevelManager.activeToplevel
    readonly property var bat: UPower.displayDevice
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    // 有線（USB 網卡）連著時，NetworkManager 會優先走它，圖示也就改顯示有線
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)

    // Hyprland 0.56 起是 Lua 設定：dispatch 接受 Lua 運算式
    function go(ws) {
        Hyprland.dispatch(`hl.dsp.focus({ workspace = "${ws}" })`);
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    DesignScale {
        Rectangle {
            id: pill
            x: 14 // 離螢幕邊緣
            y: 14
            width: root.vert ? 64 : parent.width - 28
            height: root.vert ? parent.height - 28 : 64
            radius: Theme.corner(32)
            color: Theme.s1
            border {
                width: 1
                color: Theme.s2
            }

            WheelSteps {
                onNotch: d => root.go(d > 0 ? "-1" : "+1")
            }

            // 名字：和 waybar 的 custom/logo 一樣是「 Mabylife」，直排；點了開作品集
            Item {
                id: mark
                x: root.vert ? (parent.width - width) / 2 : 18
                y: root.vert ? 22 : (parent.height - height) / 2
                width: root.vert ? 24 : name.implicitWidth
                height: root.vert ? name.implicitWidth : 24
                Text {
                    id: name
                    anchors.centerIn: parent
                    rotation: root.vert ? 90 : 0
                    text: "\u{F08C7} Mabylife"
                    font {
                        family: Theme.ui
                        pixelSize: 14
                        weight: Font.Bold
                    }
                    color: markHov.hovered ? Theme.accent : Theme.fg
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.t
                        }
                    }
                }
                // 錄影或麥克風使用中
                Rectangle {
                    visible: Sys.live
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 6
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.red
                }
                HoverHandler {
                    id: markHov
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: Quickshell.execDetached(["xdg-open", "https://mabylife.github.io/readme/"])
                }
            }

            // 工作區：目前的拉長成實心膠囊、有視窗的是實心圓點、空的是淡色圓圈
            BarStack {
                id: ws
                x: root.vert ? (parent.width - width) / 2 : mark.x + mark.width + 24
                y: root.vert ? mark.y + mark.height + 24 : (parent.height - height) / 2
                spacing: 8

                Repeater {
                    model: root.count

                    Rectangle {
                        required property int index
                        readonly property int n: index + 1
                        readonly property bool occ: (Hyprland.workspaces.values.find(w => w.id === n)?.toplevels.values.length ?? 0) > 0
                        readonly property bool on: root.active === n
                        // 雙螢幕時另一個螢幕的工作區：變暗。點了一樣切過去（焦點跳到那個螢幕）
                        readonly property bool mine: !Displays.dual || Displays.owner(n) === root.mon?.name
                        // 和 waybar 一樣：目前的是實心長膠囊，有視窗的是圓點，空的是淡淡的圓圈
                        property real len: on ? 30 : 10
                        width: root.vert ? 10 : len
                        height: root.vert ? len : 10
                        radius: 5
                        color: on ? Theme.fg : occ ? Theme.grey : Theme.clear(Theme.grey)
                        border {
                            width: on || occ ? 0 : 1.5
                            color: Theme.mute
                        }
                        opacity: (on || occ ? 1 : 0.5) * (mine ? 1 : 0.2)
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.t
                            }
                        }
                        Behavior on len {
                            NumberAnimation {
                                duration: Theme.t
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.glide
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.t
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: root.go(parent.n)
                        }
                    }
                }
            }

            // 視窗標題：工作區到時鐘之間；bar 在左邊時轉 90 度
            Item {
                id: title
                x: root.vert ? (parent.width - width) / 2 : ws.x + ws.width + 24
                y: root.vert ? ws.y + ws.height + 24 : (parent.height - height) / 2
                width: root.vert ? 20 : Math.max(0, clk.x - 24 - x)
                height: root.vert ? Math.max(0, clk.y - 24 - y) : 20
                clip: true
                visible: Theme.state.barTitle
                Caption {
                    x: (parent.width - width) / 2
                    y: (parent.height - height) / 2
                    width: root.vert ? parent.height : parent.width
                    rotation: root.vert ? 90 : 0
                    elide: Text.ElideRight
                    visible: (Hyprland.focusedWorkspace?.toplevels.values.length ?? 0) > 0
                    text: root.top ? `${root.top.appId.split(".").pop()} · ${root.top.title}` : ""
                    px: 11
                }
            }

            // 時鐘點了開月曆（bar/CalendarMenu）：和通知一樣是點擊才有功能，所以滑過有圓角底色、游標是手指
            Item {
                id: clkHit
                anchors.centerIn: clk
                width: root.vert ? 52 : clk.width + 24
                height: root.vert ? clk.height + 24 : 52
                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(width, height) / 2
                    color: Theme.s2
                    opacity: clkHov.hovered || (root.menu === "cal" && root.menuOpen) ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                        }
                    }
                }
                HoverHandler {
                    id: clkHov
                    cursorShape: Qt.PointingHandCursor
                    // 只有點開之後，滑過時鐘才算「還在用」；單純滑過不會打開
                    onHoveredChanged: if (!hovered)
                        root.hoverMenu("cal", clkHit, false)
                    else if (root.menu === "cal" && root.menuOpen)
                        root.menuHot = true
                }
                TapHandler {
                    onTapped: root.toggleCal()
                }
            }

            // 時鐘：12 小時制，和 waybar 一樣。直排時時、分上下疊，下面是 AM/PM 與日期
            BarStack {
                id: clk
                anchors.centerIn: parent
                Digits {
                    text: Qt.formatTime(clock.date, "hh AP").slice(0, 2)
                    font.pixelSize: 24
                } // 12 小時制：格式裡要有 AP，hh 才會是 01–12
                Digits {
                    visible: !root.vert
                    text: ":"
                    font.pixelSize: 24
                }
                Digits {
                    text: Qt.formatTime(clock.date, "mm")
                    font.pixelSize: 24
                }
                Caption {
                    topPadding: root.vert ? 6 : 0
                    leftPadding: root.vert ? 0 : 10
                    text: Qt.locale("en_US").toString(clock.date, "AP")
                    px: 10
                }
                Caption {
                    topPadding: root.vert ? 2 : 0
                    leftPadding: root.vert ? 0 : 8
                    text: Qt.locale("en_US").toString(clock.date, "ddd d")
                    px: 10
                }
            }

            // tray：app 的圖示（照 Caelestia），在狀態圖示上面，中間隔一條短線。滑過圖示會滑出它的選單
            BarStack {
                id: tray
                // 藏掉 Theme.state.trayHidden 裡的 app（nm-applet、blueman-applet：和 bar 的 Wi-Fi、藍牙重複）
                readonly property var shown: SystemTray.items.values.filter(i => {
                    const key = `${i.id} ${i.title}`.toLowerCase();
                    return !Theme.state.trayHidden.some(h => key.includes(h.toLowerCase()));
                })
                visible: shown.length > 0
                x: root.vert ? (parent.width - width) / 2 : status.x - width - 34
                y: root.vert ? status.y - height - 22 : (parent.height - height) / 2
                spacing: 0
                Repeater {
                    model: tray.shown
                    TrayIcon {
                        id: ti
                        required property SystemTrayItem modelData
                        item: modelData
                        onHoveredChanged: root.hoverMenu("tray", ti, hovered)
                        onMenuRequested: root.pinTray(ti)
                    }
                }
            }
            Rectangle {
                visible: tray.visible
                x: root.vert ? (parent.width - width) / 2 : status.x - 12
                y: root.vert ? status.y - 11 : (parent.height - height) / 2
                width: root.vert ? 16 : 1.5
                height: root.vert ? 1.5 : 16
                radius: 1
                color: Theme.s3
            }

            // 狀態圖示：Wi-Fi、藍牙、聲音、電池滑過出懸浮選單（不用點）；通知是唯一要點的——點了開控制中心，
            // 所以只有它滑過有底色、游標是手指。順序在 Theme.state.bar
            BarStack {
                id: status
                x: root.vert ? (parent.width - width) / 2 : parent.width - width - 22
                y: root.vert ? parent.height - height - 12 : (parent.height - height) / 2
                // 間距 0：每個圖示的感應區橫跨 bar 寬、上下相連（照 Caelestia），游標在圖示間移動不會中斷
                spacing: 0

                Repeater {
                    model: Theme.state.bar
                    Item {
                        id: part
                        required property string modelData
                        readonly property Component comp: root.parts[modelData] ?? null
                        visible: !!comp && (modelData !== "battery" || root.bat.isLaptopBattery)
                        width: root.vert ? 52 : Math.max(46, ld.width + 22)
                        height: root.vert ? Math.max(42, ld.height + 20) : 52
                        // 只有「通知」是點了才有功能（開控制中心），滑過給它圓角底色當作可點的提示
                        readonly property bool clickable: modelData === "notes"
                        Rectangle {
                            visible: part.clickable
                            anchors.fill: parent
                            radius: Math.min(width, height) / 2
                            color: Theme.s2
                            opacity: hov.hovered ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 150
                                }
                            }
                        }
                        Loader {
                            id: ld
                            anchors.centerIn: parent
                            sourceComponent: part.comp
                        }
                        TapHandler {
                            enabled: part.clickable
                            onTapped: root.trayClicked()
                        }
                        // Wi-Fi、藍牙：Wi-Fi／藍牙選單；聲音：音訊選單；電池：電量與電源模式卡片
                        HoverHandler {
                            id: hov
                            cursorShape: part.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onHoveredChanged: {
                                if (part.modelData === "wifi" || part.modelData === "bluetooth")
                                    root.hoverMenu(part.modelData === "wifi" ? "wifi" : "bt", part, hovered);
                                else if (part.modelData === "sound")
                                    root.hoverMenu("audio", part, hovered);
                                else if (part.modelData === "battery") {
                                    batteryCard.hot = hovered;
                                    batteryCard.peek(part);
                                }
                            }
                        }
                        Component.onDestruction: if (modelData === "battery")
                            batteryCard.hot = false
                    }
                }
            }
        }
    }
    readonly property var parts: ({
            layout: layoutC,
            wifi: wifiC,
            bluetooth: btC,
            sound: soundC,
            notes: notesC,
            battery: batC
        })
    Component {
        id: layoutC
        Caption {
            text: Sys.layout
            px: 10
        }
    }
    // 網路圖示：有線連著時是網路線圖示；否則是 Wi-Fi（兩段弧＋一點，端點圓頭，和電池一致；關閉時加一條斜線）
    // 懸浮選單兩種情況都是同一個（上面有線、下面 Wi-Fi）
    Component {
        id: wifiC
        Item {
            width: 20
            height: 18
            Icon {
                anchors.centerIn: parent
                visible: root.wired
                text: "\u{F0200}"
                font.pixelSize: 22 // 實心方塊比其他開放形狀的圖示看起來小，放大約 1.15 倍
            }
            Shape {
                id: wf
                visible: !root.wired
                width: 20
                height: 18
                preferredRendererType: Shape.CurveRenderer
                readonly property color ink: root.wifi?.connected ? Theme.fg : Theme.grey
                ShapePath {
                    strokeColor: wf.ink
                    strokeWidth: 2.2
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    PathAngleArc {
                        centerX: 10
                        centerY: 15
                        radiusX: 5.5
                        radiusY: 5.5
                        startAngle: 220
                        sweepAngle: 100
                    }
                    PathAngleArc {
                        centerX: 10
                        centerY: 15
                        radiusX: 10.5
                        radiusY: 10.5
                        startAngle: 220
                        sweepAngle: 100
                    }
                }
                ShapePath {
                    strokeColor: Networking.wifiEnabled ? "transparent" : wf.ink
                    strokeWidth: 2.2
                    capStyle: ShapePath.RoundCap
                    startX: 3
                    startY: 2
                    PathLine {
                        x: 17
                        y: 17
                    }
                }
                ShapePath {
                    strokeWidth: -1
                    fillColor: wf.ink
                    PathAngleArc {
                        centerX: 10
                        centerY: 15
                        radiusX: 1.9
                        radiusY: 1.9
                        startAngle: 0
                        sweepAngle: 360
                    }
                }
            }
        }
    }
    Component {
        id: btC
        Icon {
            text: Bluetooth.defaultAdapter?.enabled ? "\u{F00AF}" : "\u{F00B2}"
            color: Bluetooth.devices.values.some(d => d.connected) ? Theme.fg : Theme.grey
        }
    }
    Component {
        id: soundC
        Icon {
            text: Sys.muted ? "\u{F075F}" : "\u{F057E}"
            WheelSteps {
                onNotch: d => Sys.setVol(Sys.vol + d * 0.05)
            }
        }
    }
    Component {
        id: notesC
        Icon {
            text: Theme.state.dnd ? "\u{F009B}" : "\u{F009A}"
            color: Notes.list.length ? Theme.fg : Theme.grey
        }
    }
    // 電池：bar 在左邊時直立、電量由下往上；在上方時橫放、由左往右。充電時前面有閃電，填色會呼吸
    Component {
        id: batC
        BarStack {
            id: batc
            spacing: 8
            readonly property bool ac: !UPower.onBattery
            readonly property bool charging: root.bat.state === UPowerDeviceState.Charging
            // 呼吸用每秒 20 格更新：用動畫的話，充電期間 bar 會在每個 vsync（120Hz）都重畫。
            // 週期 2.2 秒的餘弦，等同兩段各 1.1 秒的 InOutSine
            property real phase: 0
            readonly property real pulse: charging ? 0.675 + 0.325 * Math.cos(phase * Math.PI / 1.1) : 1
            Timer {
                running: batc.charging
                interval: 50
                repeat: true
                onTriggered: batc.phase = (batc.phase + 0.05) % 2.2
                onRunningChanged: batc.phase = 0
            }
            Icon {
                visible: batc.ac
                text: "\u{F140B}"
                font.pixelSize: 14
            }
            Rectangle {
                width: root.vert ? 14 : 26
                height: root.vert ? 26 : 14
                radius: 7
                color: "transparent"
                border {
                    width: 1.5
                    color: Theme.grey
                }
                Rectangle {
                    x: 3
                    y: parent.height - 3 - height
                    width: root.vert ? parent.width - 6 : (parent.width - 6) * root.bat.percentage
                    height: root.vert ? (parent.height - 6) * root.bat.percentage : parent.height - 6
                    radius: 4
                    color: root.batLow ? Theme.red : Theme.fg
                    opacity: batc.pulse
                }
            }
            // 寬度以「100」為準：數字從 99 變 100 時旁邊的東西才不會被推動
            Caption {
                width: full.implicitWidth
                horizontalAlignment: Text.AlignHCenter
                text: Math.round(root.bat.percentage * 100)
                px: 10
            }
            Caption {
                id: full
                visible: false
                text: "100"
                px: 10
            }
        }
    }
    // ---- 懸浮選單的開關（tray、Wi-Fi、藍牙、聲音共用一套）----
    // 滑過圖示 180ms 打開，離開圖示和選單 300ms 收起；同時只開一個，在圖示之間移動時直接換過去。
    // tray 右鍵＝釘住（點項目或再右鍵才收）；Wi-Fi 輸入密碼時保持開著
    // 月曆例外：點時鐘才打開，之後一樣是離開時鐘和卡片就收起
    property string menu: ""        // "tray" | "wifi" | "bt" | "audio" | "cal"
    property var menuIcon: null
    property bool menuHot: false
    property bool menuPinned: false
    property bool menuOpen: false
    // 每種選單記住最後對齊的圖示和內容，換到別的選單時，收起的那個不會跳位置、換內容
    property var trayIcon: null
    property var statusIcon: null
    property string statusKind: ""
    property var audioIcon: null
    property var calIcon: null
    readonly property var menuWin: menu === "tray" ? trayMenu : menu === "audio" ? audioMenu : menu === "cal" ? calMenu : statusMenu
    readonly property bool menuKeep: menuHot || menuPinned || (menu !== "" && menuWin.hovered) || (menuWin === statusMenu && statusMenu.typing)
    function hoverMenu(kind, icon, on) {
        if (!on) {
            if (menuIcon === icon)
                menuHot = false;
            return;
        }
        if (menuIcon !== icon)
            menuPinned = false;
        menu = kind;
        menuIcon = icon;
        menuHot = true;
        if (kind === "tray")
            trayIcon = icon;
        else if (kind === "audio")
            audioIcon = icon;
        else {
            statusIcon = icon;
            statusKind = kind;
        }
    }
    function pinTray(icon) {
        if (menu === "tray" && menuIcon === icon && menuOpen && menuPinned) {
            menuPinned = false;
            menuOpen = false;
            return;
        }
        hoverMenu("tray", icon, true);
        menuPinned = true;
        menuOpen = true;
    }
    function toggleCal() {
        if (menu === "cal" && menuOpen) {
            menuOpen = false;
            return;
        }
        hoverMenu("cal", clkHit, true);
        calIcon = clkHit; // 打開時才算位置（直接綁 clkHit 的話，算的是排版完成前的座標）
        menuOpen = true;
    }
    onMenuKeepChanged: menuKeep ? menuOpenT.restart() : menuCloseT.restart()
    Timer {
        id: menuOpenT
        interval: 180
        onTriggered: if (root.menuKeep)
            root.menuOpen = true
    }
    Timer {
        id: menuCloseT
        interval: 300
        onTriggered: if (!root.menuKeep)
            root.menuOpen = false
    }
    // 圖示中心（bar 視窗從螢幕頂端開始，所以視窗座標就是螢幕座標）；選單置中對齊它
    function iconY(it) {
        return it ? it.mapToItem(null, 0, it.height / 2).y : 0;
    }

    TrayMenu {
        id: trayMenu
        screen: root.screen
        open: root.menuOpen && root.menu === "tray"
        item: root.trayIcon?.item ?? null
        anchorY: root.iconY(root.trayIcon)
        onDone: {
            root.menuPinned = false;
            root.menuOpen = false;
        }
    }
    StatusMenu {
        id: statusMenu
        screen: root.screen
        open: root.menuOpen && (root.menu === "wifi" || root.menu === "bt")
        kind: root.statusKind
        anchorY: root.iconY(root.statusIcon)
    }
    CalendarMenu {
        id: calMenu
        screen: root.screen
        open: root.menuOpen && root.menu === "cal"
        anchorY: root.iconY(root.calIcon)
        onDismiss: root.menuOpen = false
    }
    AudioMenu {
        id: audioMenu
        screen: root.screen
        open: root.menuOpen && root.menu === "audio"
        anchorY: root.iconY(root.audioIcon)
    }

    // ---- 電池卡片（電量、狀態、電源模式）：滑過電池圖示滑出，在 bar/BatteryCard.qml ----
    readonly property bool batLow: UPower.onBattery && root.bat.percentage < 0.15
    BatteryCard {
        id: batteryCard
        anchorItem: pill
        vert: root.vert
        bat: root.bat
        low: root.batLow
    }
}
