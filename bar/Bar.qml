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

    readonly property bool vert: Theme.state.barAt !== "top" // всё, кроме top (и неизвестное), — слева
    anchors { left: true; right: !vert; top: true; bottom: vert }
    implicitWidth: Math.ceil(78 * Theme.s)  // сбоку
    implicitHeight: Math.ceil(78 * Theme.s) // сверху
    color: "transparent"
    WlrLayershell.namespace: "blacky-bar"

    readonly property int active: Hyprland.focusedWorkspace?.id ?? 0
    // шесть точек, больше — если занят или открыт дальний
    readonly property int count: Math.min(10, Math.max(5, active, ...Hyprland.workspaces.values.filter(w => w.toplevels.values.length).map(w => w.id)))
    readonly property var top: ToplevelManager.activeToplevel
    readonly property var bat: UPower.displayDevice
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null

    // hyprland 0.56 с lua: dispatch принимает lua-выражение
    function go(ws) { Hyprland.dispatch(`hl.dsp.focus({ workspace = "${ws}" })`); }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Stage {
        Rectangle {
            id: pill
            x: 14 // от краёв экрана
            y: 14
            width: root.vert ? 64 : parent.width - 28
            height: root.vert ? parent.height - 28 : 64
            radius: Theme.corner(32)
            color: Theme.s1
            border { width: 1; color: Theme.s2 }

            Notch { onNotch: d => root.go(d > 0 ? "-1" : "+1") }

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
                    font { family: Theme.ui; pixelSize: 14; weight: Font.Bold }
                    color: markHov.hovered ? Theme.accent : Theme.fg
                    Behavior on color { ColorAnimation { duration: Theme.t } }
                }
                // 錄影或麥克風使用中
                Rectangle {
                    visible: Sys.live
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom
                    anchors.topMargin: 6
                    width: 6; height: 6; radius: 3
                    color: Theme.red
                }
                HoverHandler { id: markHov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Quickshell.execDetached(["xdg-open", "https://mabylife.github.io/readme/"]) }
            }

            // воркспейсы: текущий вытягивается в белую пилюлю, занятые серые, пустые — линия
            Pile {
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
                        // 和 waybar 一樣：目前的是實心長膠囊，有視窗的是圓點，空的是淡淡的圓圈
                        property real len: on ? 30 : 10
                        width: root.vert ? 10 : len
                        height: root.vert ? len : 10
                        radius: 5
                        color: on ? Theme.fg : occ ? Theme.grey : Theme.clear(Theme.grey)
                        border { width: on || occ ? 0 : 1.5; color: Theme.mute }
                        opacity: on || occ ? 1 : 0.5
                        Behavior on len { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
                        Behavior on color { ColorAnimation { duration: Theme.t } }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.go(parent.n) }
                    }
                }
            }

            // заголовок окна: от воркспейсов до часов, сбоку — повёрнутый
            Item {
                id: title
                x: root.vert ? (parent.width - width) / 2 : ws.x + ws.width + 24
                y: root.vert ? ws.y + ws.height + 24 : (parent.height - height) / 2
                width: root.vert ? 20 : Math.max(0, clk.x - 24 - x)
                height: root.vert ? Math.max(0, clk.y - 24 - y) : 20
                clip: true
                visible: Theme.state.barTitle
                Lb {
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

            // 時鐘：12 小時制，和 waybar 一樣。直排時時、分上下疊，下面是 AM/PM 與日期
            Pile {
                id: clk
                anchors.centerIn: parent
                Num { text: Qt.formatTime(clock.date, "hh AP").slice(0, 2); font.pixelSize: 24 } // 12 小時制：格式裡要有 AP，hh 才會是 01–12
                Num { visible: !root.vert; text: ":"; font.pixelSize: 24 }
                Num { text: Qt.formatTime(clock.date, "mm"); font.pixelSize: 24 }
                Lb {
                    topPadding: root.vert ? 6 : 0
                    leftPadding: root.vert ? 0 : 10
                    text: Qt.locale("en_US").toString(clock.date, "AP")
                    px: 10
                }
                Lb {
                    topPadding: root.vert ? 2 : 0
                    leftPadding: root.vert ? 0 : 8
                    text: Qt.locale("en_US").toString(clock.date, "ddd d")
                    px: 10
                }
            }

            // tray：app 的圖示（照 Caelestia），在狀態圖示上面，中間隔一條短線。滑過圖示會滑出它的選單
            Pile {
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
                        onHoveredChanged: root.trayHover(ti, hovered)
                        onMenuRequested: root.trayPin(ti)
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
            Pile {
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
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                        }
                        Loader { id: ld; anchors.centerIn: parent; sourceComponent: part.comp }
                        TapHandler { enabled: part.clickable; onTapped: root.trayClicked() }
                        // Wi-Fi、藍牙：Wi-Fi／藍牙選單；聲音：音訊選單；電池：電量與電源模式卡片
                        HoverHandler {
                            id: hov
                            cursorShape: part.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onHoveredChanged: {
                                if (part.modelData === "wifi" || part.modelData === "bluetooth") root.statusHover(part.modelData === "wifi" ? "wifi" : "bt", part, hovered);
                                else if (part.modelData === "sound") root.audioHover(part, hovered);
                                else if (part.modelData === "battery") { root.batHot = hovered; root.peek(part); }
                            }
                        }
                        Component.onDestruction: if (modelData === "battery") root.batHot = false
                    }
                }
            }
        }
    }
    readonly property var parts: ({ layout: layoutC, wifi: wifiC, bluetooth: btC, sound: soundC, notes: notesC, battery: batC })
    Component { id: layoutC; Lb { text: Sys.layout; px: 10 } }
    // сеть: две дуги и точка, концы круглые, как у батареи; выключен — косая черта
    Component {
        id: wifiC
        Shape {
            id: wf
            width: 20
            height: 18
            preferredRendererType: Shape.CurveRenderer
            readonly property color ink: root.wifi?.connected ? Theme.fg : Theme.grey
            ShapePath {
                strokeColor: wf.ink; strokeWidth: 2.2; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 5.5; radiusY: 5.5; startAngle: 220; sweepAngle: 100 }
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 10.5; radiusY: 10.5; startAngle: 220; sweepAngle: 100 }
            }
            ShapePath {
                strokeColor: Networking.wifiEnabled ? "transparent" : wf.ink; strokeWidth: 2.2; capStyle: ShapePath.RoundCap
                startX: 3; startY: 2
                PathLine { x: 17; y: 17 }
            }
            ShapePath {
                strokeWidth: -1; fillColor: wf.ink
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 1.9; radiusY: 1.9; startAngle: 0; sweepAngle: 360 }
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
            Notch { onNotch: d => Sys.setVol(Sys.vol + d * 0.05) }
        }
    }
    Component {
        id: notesC
        Icon {
            text: Theme.state.dnd ? "\u{F009B}" : "\u{F009A}"
            color: Notes.list.length ? Theme.fg : Theme.grey
        }
    }
    // слева батарея стоит, заряд растёт снизу; сверху — лежит, растёт слева. На зарядке — молния первой, заливка дышит, пока заряжается
    Component {
        id: batC
        Pile {
            id: batc
            spacing: 8
            readonly property bool ac: !UPower.onBattery
            readonly property bool charging: root.bat.state === UPowerDeviceState.Charging
            // дыхание шагом 20 кадров/с, как шар в home/Back: анимация гнала бы бар на каждом vsync (120 Гц) все часы
            // зарядки. Косинус с периодом 2,2 с — те же два InOutSine по 1,1 с
            property real phase: 0
            readonly property real pulse: charging ? 0.675 + 0.325 * Math.cos(phase * Math.PI / 1.1) : 1
            Timer { running: batc.charging; interval: 50; repeat: true; onTriggered: batc.phase = (batc.phase + 0.05) % 2.2; onRunningChanged: batc.phase = 0 }
            Icon { visible: batc.ac; text: "\u{F140B}"; font.pixelSize: 14 }
            Rectangle {
                width: root.vert ? 14 : 26
                height: root.vert ? 26 : 14
                radius: 7
                color: "transparent"
                border { width: 1.5; color: Theme.grey }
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
            // ширина — под «100»: сверху трей прижат вправо, 99 → 100 сдвигал бы всё левее
            Lb { width: full.implicitWidth; horizontalAlignment: Text.AlignHCenter; text: Math.round(root.bat.percentage * 100); px: 10 }
            Lb { id: full; visible: false; text: "100"; px: 10 }
        }
    }
    // ---- батарея и режим питания: навёл на батарею или засечки — карточка сбоку от бара (со стороны экрана), как поповер caelestia.
    // Заряд Doto, статус, шкала; ниже режимы кругами с засечками — клик выбирает, под курсором — что он делает.
    // Ушёл и с бара, и с карточки — гаснет ----
    // ---- tray 選單：滑過圖示 180ms 打開，離開圖示和選單 300ms 收起；右鍵釘住，點項目或再右鍵才收 ----
    property var trayIcon: null
    property bool trayHot: false
    property bool trayPinned: false
    readonly property bool trayKeep: trayHot || trayMenu.hovered || trayPinned
    function trayHover(icon, on) {
        if (on) {
            root.statusHot = false; statusMenu.open = false; // 同時只開一個選單
            root.audioHot = false; audioMenu.open = false;
            if (trayIcon !== icon) trayPinned = false;
            trayIcon = icon;
            trayHot = true;
        } else if (trayIcon === icon) trayHot = false;
    }
    function trayPin(icon) {
        if (trayIcon === icon && trayMenu.open && trayPinned) { trayPinned = false; trayMenu.open = false; return; }
        trayIcon = icon;
        trayPinned = true;
        trayMenu.open = true;
    }
    onTrayKeepChanged: trayKeep ? trayOpenT.restart() : trayCloseT.restart()
    Timer { id: trayOpenT; interval: 180; onTriggered: if (root.trayKeep) trayMenu.open = true }
    Timer { id: trayCloseT; interval: 300; onTriggered: if (!root.trayKeep) trayMenu.open = false }
    // ---- Wi-Fi／藍牙選單：和 tray 選單同樣的開關節奏；輸入密碼時保持開著 ----
    property string statusKind: ""
    property var statusIcon: null
    property bool statusHot: false
    readonly property bool statusKeep: statusHot || statusMenu.hovered || statusMenu.typing
    function statusHover(kind, icon, on) {
        if (on) {
            root.trayHot = false; root.trayPinned = false; trayMenu.open = false; // 同時只開一個選單
            root.audioHot = false; audioMenu.open = false;
            statusKind = kind;
            statusIcon = icon;
            statusHot = true;
        } else if (statusIcon === icon) statusHot = false;
    }
    onStatusKeepChanged: statusKeep ? statusOpenT.restart() : statusCloseT.restart()
    Timer { id: statusOpenT; interval: 180; onTriggered: if (root.statusKeep) statusMenu.open = true }
    Timer { id: statusCloseT; interval: 300; onTriggered: if (!root.statusKeep) statusMenu.open = false }
    // ---- 音訊選單 ----
    property var audioIcon: null
    property bool audioHot: false
    readonly property bool audioKeep: audioHot || audioMenu.hovered
    function audioHover(icon, on) {
        if (on) {
            root.trayHot = false; root.trayPinned = false; trayMenu.open = false;
            root.statusHot = false; statusMenu.open = false;
            audioIcon = icon;
            audioHot = true;
        } else if (audioIcon === icon) audioHot = false;
    }
    onAudioKeepChanged: audioKeep ? audioOpenT.restart() : audioCloseT.restart()
    Timer { id: audioOpenT; interval: 180; onTriggered: if (root.audioKeep) audioMenu.open = true }
    Timer { id: audioCloseT; interval: 300; onTriggered: if (!root.audioKeep) audioMenu.open = false }
    AudioMenu {
        id: audioMenu
        screen: root.screen
        anchorY: root.audioIcon ? root.audioIcon.mapToItem(null, 0, root.audioIcon.height / 2).y : 0
    }

    StatusMenu {
        id: statusMenu
        screen: root.screen
        kind: root.statusKind
        anchorY: root.statusIcon ? root.statusIcon.mapToItem(null, 0, root.statusIcon.height / 2).y : 0
    }

    TrayMenu {
        id: trayMenu
        item: root.trayIcon?.item ?? null
        screen: root.screen
        // 圖示中心（bar 視窗從螢幕頂端開始，所以視窗座標就是螢幕座標）；選單置中對齊它
        anchorY: root.trayIcon ? root.trayIcon.mapToItem(null, 0, root.trayIcon.height / 2).y : 0
        onDone: { root.trayPinned = false; open = false; }
    }

    property bool batHot: false
    property bool tickHot: false
    readonly property var profiles: [
        { p: PowerProfile.PowerSaver, name: "saver", icon: "\u{F032A}", what: "省電：降低效能、延長電池" },
        { p: PowerProfile.Balanced, name: "balanced", icon: "\u{F05D1}", what: "平衡：一般使用" },
    ].concat(PowerProfiles.hasPerformanceProfile ? [{ p: PowerProfile.Performance, name: "perform", icon: "\u{F04C5}", what: "效能：全速，比較耗電" }] : [])
    readonly property bool powHot: batHot || tickHot || popHov.hovered
    readonly property bool batLow: UPower.onBattery && root.bat.percentage < 0.15
    // карточка встаёт по тому, на что навели (батарея или засечки): сбоку — низом к его низу, сверху — правым краем к его правому;
    // пока видна — не прыгает
    property point popAt
    function peek(it) { if (!pop.visible) popAt = it.mapToItem(pill, it.width, it.height); }
    property bool powOpen: false
    property int powPeek: -1
    onPowHotChanged: powHot ? powOpenT.restart() : powCloseT.restart()
    Timer { id: powOpenT; interval: 180; onTriggered: if (root.powHot) root.powOpen = true }
    Timer { id: powCloseT; interval: 300; onTriggered: if (!root.powHot) root.powOpen = false }
    function hm(sec) { const m = Math.round(sec / 60); return m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} m` : `${m} m`; }
    readonly property string batState: root.bat.state === UPowerDeviceState.Charging
        ? "charging" + (root.bat.timeToFull ? ` · full in ${hm(root.bat.timeToFull)}` : "")
        : !UPower.onBattery ? "on ac · full"
        : "on battery" + (root.bat.timeToEmpty ? ` · ${hm(root.bat.timeToEmpty)} left` : "")

    PopupWindow {
        id: pop
        property real t: root.powOpen ? 1 : 0
        Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        visible: t > 0
        // от внутреннего края пилюли бара с зазором 14; сбоку растёт вверх от popAt, сверху — вниз и влево
        anchor.item: pill
        anchor.rect: root.vert ? Qt.rect(pill.width + 14, root.popAt.y, 1, 1) : Qt.rect(root.popAt.x, pill.height + 14, 1, 1)
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: root.vert ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Left
        implicitWidth: Math.ceil(440 * Theme.s)
        implicitHeight: Math.ceil(card.height * Theme.s)
        color: "transparent"

        Stage {
            Rectangle {
                id: card
                width: 440
                height: body.height + 52
                radius: Theme.corner(36)
                color: Theme.s1
                border { width: 1; color: Theme.s2 }
                opacity: pop.t
                transform: Translate { x: root.vert ? -16 * (1 - pop.t) : 0; y: root.vert ? 0 : -16 * (1 - pop.t) }
                HoverHandler { id: popHov }

                Column {
                    id: body
                    x: 26
                    y: 26
                    width: parent.width - 52
                    spacing: 18

                    Row {
                        spacing: 14
                        Num { text: Math.round(root.bat.percentage * 100); font.pixelSize: 72 }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Lb { text: "% battery"; color: Theme.fg }
                            Lb { text: root.batState }
                        }
                    }
                    Seg { width: parent.width; height: 6; n: 24; f: root.bat.percentage; on: root.batLow ? Theme.red : Theme.fg }

                    Lb { topPadding: 6; text: "power mode" }
                    // power-profiles-daemon：省電／平衡／效能（glyph 原本用自己的 rules.json 改 Hyprland 設定，這裡不碰）
                    Row {
                        spacing: (body.width - root.profiles.length * 80) / Math.max(1, root.profiles.length - 1)
                        Repeater {
                            model: root.profiles
                            Column {
                                id: mo
                                required property var modelData
                                required property int index
                                readonly property bool on: PowerProfiles.profile === modelData.p
                                spacing: 10
                                Rectangle {
                                    width: 80
                                    height: 80
                                    radius: 40
                                    color: mo.on ? Theme.fg : moHov.hovered ? Theme.s3 : Theme.s2
                                    Behavior on color { ColorAnimation { duration: Theme.t } }
                                    Icon { anchors.centerIn: parent; text: mo.modelData.icon; font.pixelSize: 26; color: mo.on ? Theme.ink : Theme.fg }
                                    HoverHandler {
                                        id: moHov
                                        cursorShape: Qt.PointingHandCursor
                                        onHoveredChanged: if (hovered) root.powPeek = mo.index; else if (root.powPeek === mo.index) root.powPeek = -1
                                    }
                                    TapHandler { onTapped: PowerProfiles.profile = mo.modelData.p }
                                }
                                Lb { anchors.horizontalCenter: parent.horizontalCenter; text: mo.modelData.name; color: mo.on ? Theme.fg : Theme.grey }
                            }
                        }
                    }
                    Lb {
                        readonly property int i: root.powPeek >= 0 ? root.powPeek : Math.max(0, root.profiles.findIndex(x => x.p === PowerProfiles.profile))
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.profiles[i]?.what ?? ""
                    }
                }
            }
        }
    }
}
