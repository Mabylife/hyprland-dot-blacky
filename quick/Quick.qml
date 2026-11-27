import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// blacky 控制中心（版型來自 glyph 的 Quick）：Super+S 或點 bar 的狀態圖示，或滑到螢幕右緣。
// 時鐘、Wi-Fi／藍牙（右鍵展開清單）、開關、亮度與音量、媒體播放（mpris）、通知。
// 拿掉了 glyph 的設定鈕、VPN、Nothing 耳機、深淺色、遊戲模式與電源模式列（電源模式在 bar 的電池卡片）
PanelWindow {
    id: root

    signal powerRequested
    signal portalRequested

    property bool open: false
    // peeked — открыта наведением на правый край (Hot): клавиатуру не забирает, курсор ушёл с панели — закрывается сама
    property bool peeked: false
    function toggle() { peeked = false; open = !open; }
    function close() { open = false; }
    // клик внутри — панель приколота: дальше закрывается как обычно (esc, мимо), наведение её больше не решает
    function pin() { peeked = false; }
    function peek() {
        if (open) return;
        peeked = true;
        open = true;
    }
    // 展開的清單："wifi" | "bt"（在兩顆膠囊下面），"" 是沒有
    property string pick: ""
    onOpenChanged: if (!open) pick = ""
    // курсор 500мс вне панели и полосы Hot — закрываем. seen: Hyprland не отдаёт курсор свежей поверхности, пока мышь не сдвинется —
    // до первого движения неизвестно, где он, и панель ждёт (иначе у неподвижного курсора открывалась и тут же закрывалась)
    Timer { interval: 500; running: root.open && root.peeked && seen.hovered && !keep.hovered && !edge.hovered; onTriggered: root.close() }

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }

    visible: t > 0
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open && !peeked ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-quick"

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var net: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btDev: Bluetooth.devices.values.find(d => d.connected) ?? null
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35 * root.t
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Stage {
        id: stage
        HoverHandler { id: seen }
        // зона наведения: панель и полоса до края экрана — курсор у самого края не считается «ушёл», иначе она закрылась бы
        // и тут же открылась. Панель внутри зоны, а не соседом: HoverHandler кнопки (клетки режимов, строки Picker) гасит
        // наведение соседа под собой, а предка — нет
        Item {
            anchors { right: parent.right; bottom: parent.bottom }
            width: panel.width + panel.anchors.rightMargin
            height: panel.height + 14
            HoverHandler { id: keep }
            Rectangle {
                id: panel
                anchors { right: parent.right; rightMargin: 14 - 24 * (1 - root.t); bottom: parent.bottom; bottomMargin: 14 }
                width: 470
                height: col.height + 2 * Theme.panelPad
                opacity: root.t
                radius: Theme.panelR // 同心：面板 48 − 內距 24 = 卡片 24
                color: Theme.s1
                border { width: 1; color: Theme.s2 }
                focus: true
                Keys.onEscapePressed: root.close()
                MouseArea { anchors.fill: parent } // клик по панели не закрывает

                Column {
                    id: col
                    x: Theme.panelPad
                    y: Theme.panelPad
                    width: parent.width - 2 * Theme.panelPad
                    // 間距（參考 iOS／Android／macOS 控制中心）：所有元件對齊同一組左右邊線；
                    // 同一組內 12（水平、垂直一致），組與組之間 20（時鐘列、開關、滑桿、播放器、通知）
                    spacing: 20

                    Item {
                        width: parent.width
                        height: 54
                        Row {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14
                            Num { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(clock.date, "h:mm AP").split(" ")[0]; font.pixelSize: 40 }
                            Lb { anchors.verticalCenter: parent.verticalCenter; text: Qt.locale("en_US").toString(clock.date, "AP"); px: 14; color: Theme.fg }
                            Lb { anchors.verticalCenter: parent.verticalCenter; text: Qt.locale("en_US").toString(clock.date, "ddd d MMM") }
                        }
                        Row {
                            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            spacing: 14
                            Round { icon: "\u{F0425}"; onClicked: { root.close(); root.powerRequested(); } }
                        }
                    }

                    Column {
                        id: toggles
                        width: parent.width
                        spacing: 12
                    Column {
                        id: nets
                        width: parent.width
                        Row {
                            id: pills
                            width: parent.width
                            spacing: 12
                            Pill {
                                on: Networking.wifiEnabled
                                icon: on ? "\u{F05A9}" : "\u{F05AA}"
                                name: "Wi-Fi"
                                sub: !on ? "" : (Networking.connectivity === NetworkConnectivity.Portal ? "sign in · " : "") + (root.net?.name ?? "not connected") // 開關狀態看膠囊本身，不寫 off
                                picked: root.pick === "wifi"
                                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                onMenu: root.pick = picked ? "" : "wifi"
                            }
                            Pill {
                                on: root.bt?.enabled ?? false
                                icon: on ? "\u{F00AF}" : "\u{F00B2}"
                                name: "Bluetooth"
                                sub: !on ? "" : root.btDev?.name ?? ""
                                picked: root.pick === "bt"
                                onClicked: if (root.bt) root.bt.enabled = !root.bt.enabled
                                onMenu: root.pick = picked ? "" : "bt"
                            }
                        }
                        // список выезжает высотой, как уведомления. Отступ над ним — внутри: Column вставил бы свой рывком
                        Item {
                            width: parent.width
                            height: picker.open ? picker.height + 12 : 0
                            Behavior on height { enabled: true; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
                            visible: height > 0
                            clip: true
                            Picker {
                                id: picker
                                y: 12
                                width: parent.width
                                kind: root.pick
                                onTouched: root.pin()
                                onPortalRequested: root.portalRequested()
                                // потолок — экран минус остальная панель (уведомления сожмутся до нуля): шесть сетей не выталкивают шапку за экран
                                max: stage.height - 28 - 2 * Theme.panelPad - 12 - pills.height - toggles.spacing - tiles.height
                                    - col.children.filter(c => c.visible && c !== toggles && c !== notes).reduce((s, c) => s + c.height + col.spacing, 0)
                            }
                        }
                    }

                    // 開關鈕：四欄填滿寬度、欄距 12，邊緣和間距都和上面的膠囊一致
                    Grid {
                        id: tiles
                        width: parent.width
                        columns: 4
                        columnSpacing: 12
                        rowSpacing: 12
                        Tile { icon: "\u{F009B}"; name: "dnd"; on: Theme.state.dnd; onClicked: Theme.state.dnd = !Theme.state.dnd }
                        Tile { icon: "\u{F0594}"; name: "night"; on: Sys.night; onClicked: Sys.toggleNight() }
                        Tile { icon: "\u{F001D}"; name: "airplane"; on: Sys.air; onClicked: Sys.toggleAir() }
                        Tile { icon: "\u{F0176}"; name: "caffeine"; on: Sys.caffeine; onClicked: Sys.caffeine = !Sys.caffeine }
                        Tile { icon: on ? "\u{F036C}" : "\u{F036D}"; name: "mic"; on: Sys.micOn; onClicked: Sys.toggleMic() }
                        Tile { icon: "\u{F044A}"; name: "record"; on: Sys.rec; onClicked: { root.close(); Sys.toggleRec(); } }
                        Tile { icon: Sys.muted ? "\u{F075F}" : "\u{F057E}"; name: "sound"; on: !Sys.muted; onClicked: Sys.toggleMute() }
                        Tile { icon: "\u{F0100}"; name: "screenshot"; onClicked: { root.close(); Sys.sh("sleep 0.4; grim -g \"$(slurp)\" - | swappy -f -"); } }
                    }
                    } // toggles

                    Column {
                        width: parent.width
                        spacing: 12
                        Slider { icon: "\u{F00E0}"; visible: Sys.hasBri; value: Sys.bri; onMoved: v => Sys.setBri(v) }
                        Slider { icon: Sys.muted ? "\u{F075F}" : "\u{F057E}"; value: Sys.muted ? 0 : Sys.vol; onMoved: v => Sys.setVol(v) }
                    }

                    // 迷你播放器：高 86、圓角 = 面板卡片 26。內外圓角同心——封面離邊 12，所以封面圓角 26 − 12 = 14；
                    // 右邊「下一首」的圓形回饋區直徑 38，上下各留 24，右邊也留 24。背景是模糊的封面，跟著卡片的圓角裁切
                    Rectangle {
                        id: mini
                        visible: !!Media.player
                        width: parent.width
                        height: 86
                        radius: Theme.cardR // 面板裡的卡片；封面圓角自動 = 24 − 12 = 12
                        color: Theme.s2

                        // 模糊封面背景（照 Caelestia / iOS 的播放卡片），上面疊一層卡片色讓字看得清楚
                        Item {
                            anchors.fill: parent
                            visible: cover.status === Image.Ready
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: miniMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }
                            Image {
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: Media.player?.trackArtUrl ?? ""
                                asynchronous: true
                                layer.enabled: true
                                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 48; saturation: 0.15 }
                            }
                            Rectangle { anchors.fill: parent; color: Theme.s2; opacity: 0.72 }
                        }
                        Rectangle { id: miniMask; anchors.fill: parent; radius: mini.radius; visible: false; layer.enabled: true }

                        // 封面：點了打開播放器（MPRIS raise）
                        Rectangle {
                            id: mart
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 62; height: 62
                            radius: mini.radius - x
                            color: Theme.s3
                            Icon { anchors.centerIn: parent; visible: cover.status !== Image.Ready; text: "\u{F075A}"; color: Theme.grey }
                            Image {
                                id: cover
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                source: Media.player?.trackArtUrl ?? ""
                                asynchronous: true
                                layer.enabled: true
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: artMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                            }
                            Rectangle { id: artMask; anchors.fill: parent; radius: mart.radius; visible: false; layer.enabled: true }
                            TapHandler { enabled: !!Media.player?.canRaise; onTapped: { Media.player.raise(); root.close(); } }
                            StateLayer { visible: !!Media.player?.canRaise }
                        }
                        Column {
                            anchors { left: mart.right; leftMargin: 16; right: mctl.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: Media.player?.trackTitle || "Nothing playing"; font { family: Theme.ui; pixelSize: 16; weight: Font.DemiBold } color: Theme.fg }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: Media.player?.trackArtist ?? ""; font { family: Theme.ui; pixelSize: 13 } color: Theme.grey }
                        }
                        Controls { id: mctl; anchors { right: parent.right; rightMargin: (mini.height - 20 * 1.9) / 2; verticalCenter: parent.verticalCenter } size: 20; play: 44 }
                    }

                    Item {
                        width: parent.width
                        height: 20
                        Lb { x: 6; text: `notifications · ${Notes.list.length}` }
                        Rectangle {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            visible: Notes.list.length > 0
                            width: clr.width + 20
                            height: 26
                            radius: 13
                            color: "transparent"
                            Lb { id: clr; anchors.centerIn: parent; text: "clear all"; color: Theme.fg }
                            TapHandler { onTapped: { root.pin(); Notes.clear(); } }
                            StateLayer {}
                        }
                    }

                    // карточки уведомлений, свежие сверху; не влезли — листаются
                    ListView {
                        id: notes
                        width: parent.width
                        height: Math.max(0, Math.min(shown, stage.height - 28 - 44 - y))
                        visible: shown > 0
                        // плавно — по контенту (clear all, dismiss); потолок сразу: Picker или плеер выше не выталкивают шапку за экран
                        property real shown: contentHeight
                        Behavior on shown { enabled: true; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
                        clip: true
                        spacing: 10
                        model: Notes.list.slice().reverse()
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            required property var modelData
                            readonly property var n: modelData
                            width: notes.width
                            height: Math.max(body.height, 42) + 32
                            StateLayer { z: 1 }
                            radius: Theme.cardR // 面板裡的卡片
                            color: Theme.s2
                            border { width: n.urgency === NotificationUrgency.Critical ? 1 : 0; color: Theme.red }

                            Rectangle {
                                x: 16
                                y: 16
                                width: 42
                                height: 42
                                radius: Theme.inner(Theme.cardR, 16) // 貼卡片左上角：24 − 16 = 8（圓角方形，像 iOS 通知的 app 圖示）
                                color: Theme.s3
                                Icon { anchors.centerIn: parent; text: "\u{F009A}"; visible: !nicon.visible }
                                Image {
                                    id: nicon
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    visible: status === Image.Ready
                                    source: n.appIcon ? Quickshell.iconPath(n.appIcon, true) : ""
                                    sourceSize: Qt.size(24, 24)
                                }
                            }
                            Column {
                                id: body
                                x: 74
                                y: 16
                                width: parent.width - x - 18
                                Lb { width: parent.width; elide: Text.ElideRight; text: `${n.appName || "app"} · ${Notes.ago(n, clock.date.getTime())}`; px: 11 }
                                Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: n.summary; font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold } color: Theme.fg }
                                Text {
                                    width: parent.width
                                    visible: !!n.body
                                    topPadding: 2
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                    text: n.body
                                    font { family: Theme.ui; pixelSize: 14 }
                                    color: Theme.grey
                                }
                            }
                            // клик — действие по умолчанию (если есть) и убрать. invoke() сам закрывает уведомление, а с ним
                            // и эту карточку — дальше только через свою ссылку, и dismiss, лишь если ещё живо
                            TapHandler {
                                onTapped: {
                                    root.pin();
                                    const it = n;
                                    it.actions.find(a => a.identifier === "default")?.invoke();
                                    if (it.tracked) it.dismiss();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    // полоса Hot: панель ложится поверх неё, курсор на ней держит панель, как и сама панель
    Item {
        anchors { right: parent.right; bottom: parent.bottom }
        width: 2
        height: Math.round(parent.height * 0.8)
        HoverHandler { id: edge }
    }

    // круглая кнопка в шапке
    component Round: Rectangle {
        property string icon
        signal clicked
        width: 44
        height: 44
        radius: 22
        color: Theme.s2
        Icon { anchors.centerIn: parent; text: parent.icon }
        TapHandler { onTapped: { root.pin(); parent.clicked(); } }
        StateLayer {}
    }
    // 膠囊：開＝實心底、深色字。點圓形圖示開關，點其他地方展開清單（箭頭表示是否展開）
    component Pill: Rectangle {
        id: pill
        property bool on
        property bool picked
        signal menu
        property string icon
        property string name
        property string sub
        signal clicked
        width: (col.width - 12) / 2
        height: 76
        radius: Theme.corner(38)
        color: on ? Theme.fg : Theme.s2
        Behavior on color { ColorAnimation { duration: Theme.t } }
        // 整顆膠囊的回饋層：放第一個，在圓形和文字下面
        StateLayer { tint: pill.on ? Theme.ink : Theme.fg }
        Rectangle {
            id: pi
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 52
            height: 52
            radius: 26
            color: pill.on ? Theme.ink : Theme.s3
            Icon { anchors.centerIn: parent; text: pill.icon; font.pixelSize: 22 }
            // 圓形是開關：自己一層回饋，滑過時比整顆膠囊更明顯
            StateLayer { tint: Theme.fg }
        }
        Column {
            anchors { left: pi.right; leftMargin: 12; right: chev.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            Text { text: pill.name; font { family: Theme.ui; pixelSize: 16; weight: Font.DemiBold } color: pill.on ? Theme.ink : Theme.fg }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: pill.sub
                visible: text !== ""
                font { family: Theme.mono; pixelSize: 11; letterSpacing: 0.9; capitalization: Font.AllUppercase }
                color: pill.on ? Theme.ink : Theme.fg
                opacity: 0.6
            }
        }
        Icon {
            id: chev
            anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
            text: "\u{F0140}"
            font.pixelSize: 18
            color: pill.on ? Theme.ink : Theme.fg
            opacity: pill.picked ? 1 : 0.4
            rotation: pill.picked ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        }
        // 照 iPhone 控制中心：點左邊圓形圖示＝開關；點膠囊其他地方（名稱、箭頭）＝展開清單。右鍵也是展開清單
        TapHandler {
            onTapped: ep => {
                root.pin();
                const q = pill.mapToItem(pi, ep.position.x, ep.position.y);
                if (q.x >= 0 && q.y >= 0 && q.x <= pi.width && q.y <= pi.height) pill.clicked();
                else pill.menu();
            }
        }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: { root.pin(); pill.menu(); } }
    }
    // круглая плитка 68: вкл — белый круг. Правый клик — menu (у record — настройки записи), открыто — подпись белая
    component Tile: Column {
        id: tile
        property bool on
        property bool picked
        signal menu
        property string icon
        property string name
        signal clicked
        // 按鈕填滿欄寬（iOS／Android 快速設定的做法）：四欄、欄距 12，和上面兩顆膠囊同一套形狀與間距
        width: (col.width - 3 * 12) / 4
        spacing: 8
        Rectangle {
            width: parent.width
            height: 56
            radius: height / 2
            color: tile.on ? Theme.fg : Theme.s2
            Behavior on color { ColorAnimation { duration: Theme.t } }
            Icon { anchors.centerIn: parent; text: tile.icon; font.pixelSize: 24; color: tile.on ? Theme.ink : Theme.fg }
            TapHandler { onTapped: { root.pin(); tile.clicked(); } }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: { root.pin(); tile.menu(); } }
            StateLayer { tint: tile.on ? Theme.ink : Theme.fg }
        }
        Lb { anchors.horizontalCenter: parent.horizontalCenter; text: tile.name; px: 10; color: tile.picked ? Theme.fg : Theme.grey }
    }
    // слайдер: залитая часть — белая пилюля с иконкой, пустая — ряд точек
    component Slider: Rectangle {
        id: sl
        property real value
        property string icon
        signal moved(real v)
        readonly property real shown: area.pressed ? area.v : value
        width: col.width
        height: 54
        radius: Theme.corner(27)
        color: Theme.s2
        // 空的部分：一條細線（glyph 原本是一排點）
        Rectangle {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            width: sl.width - 40
            height: 2
            radius: 1
            color: Theme.mute
            opacity: 0.6
        }
        Rectangle {
            width: Math.max(height, sl.width * sl.shown)
            height: parent.height
            radius: Theme.corner(27)
            color: Theme.fg
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: sl.icon; font.pixelSize: 21; color: Theme.ink }
        }
        Rectangle {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: val.width + 16
            height: val.height + 8
            radius: Theme.inner(27, (54 - height) / 2) // 同心：滑桿圓角 27 − 上下間距
            color: Theme.s2
            Lb { id: val; anchors.centerIn: parent; text: Math.round(sl.shown * 100) }
        }
        StateLayer {}
        MouseArea {
            id: area
            cursorShape: Qt.PointingHandCursor
            property real v
            property real wacc: 0
            anchors.fill: parent
            preventStealing: true
            function set(x) { v = Math.max(0, Math.min(1, x / width)); sl.moved(v); }
            // pin на отпускании: в панели, открытой наведением, он отдаёт ей клавиатуру (None → Exclusive), и Hyprland на это
            // отпускает все кнопки мыши — первый drag после peek доезжал до точки клика и обрывался
            onPressed: e => set(e.x)
            onPositionChanged: e => set(e.x)
            onReleased: root.pin()
            // колесо: засечка — 5 %, тачпад (у него фаза жеста, у колеса нет) вчетверо медленнее, иначе свайп — полшкалы.
            // Копим до 2 %: мелкие шаги тачпада съедает округление подсветки, и каждый пускал бы brightnessctl.
            // Без pin: прокрутка — не клик, панель с края закрывается сама и клавиатуру не берёт. Направление — пальцев,
            // как у Slider в Qt: natural scroll (inverted) не разворачивает, вправо и от себя — больше
            onWheel: e => {
                wacc += (e.inverted ? -1 : 1) * (e.angleDelta.y || -e.angleDelta.x) / 120 * 0.05 * (e.phase === Qt.NoScrollPhase ? 1 : 0.25);
                if (Math.abs(wacc) < 0.02)
                    return;
                sl.moved(Math.max(0, Math.min(1, sl.shown + wacc)));
                wacc = 0;
            }
        }
    }
}
