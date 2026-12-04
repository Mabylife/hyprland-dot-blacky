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
    // 開著時外接螢幕的 DDC 狀態輪詢快一點
    Binding { target: Ddc; property: "watch"; value: root.open }
    // peeked：滑到右緣探出來的（EdgeHover）。不搶鍵盤，游標離開面板就自己收起
    property bool peeked: false
    function toggle() { peeked = false; open = !open; }
    function close() { open = false; }
    // 在面板裡點一下＝固定：之後照一般方式關閉（Esc、點外面），不再因游標離開而收起
    function pin() { peeked = false; }
    function peek() {
        if (open) return;
        peeked = true;
        open = true;
    }
    // 展開的清單："wifi" | "bt"（在兩顆膠囊下面），"" 是沒有
    property string pick: ""
    onOpenChanged: if (!open) pick = ""
    // 游標離開面板和右緣感應條 500ms 就收起。seen：游標還沒動之前，Hyprland 不會告訴新視窗游標在哪，
    // 所以要等第一次移動（否則游標沒動時，面板會一打開就立刻收起）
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
    readonly property bool wired: Networking.devices.values.some(d => d.type === DeviceType.Wired && d.connected)
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btDev: Bluetooth.devices.values.find(d => d.connected) ?? null
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35 * root.t
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    DesignScale {
        id: stage
        HoverHandler { id: seen }
        // 感應範圍：面板＋到螢幕邊緣的那一條，游標貼著邊緣不算離開（否則會一收起又立刻打開）。
        // 面板放在這個範圍裡面、而不是旁邊：按鈕的 HoverHandler（開關、清單列）會蓋掉同層的滑過偵測，
        // 但不會蓋掉上層的
        Item {
            anchors { right: parent.right; bottom: parent.bottom }
            width: panel.width + panel.anchors.rightMargin
            height: panel.height + 14
            HoverHandler { id: keep }
            Rectangle {
                id: panel
                anchors { right: parent.right; rightMargin: 14 - 24 * (1 - root.t); bottom: parent.bottom; bottomMargin: 14 }
                width: Theme.ccPanelWidth // 由方格網推出：四格＋三個間距＋兩側內距
                height: col.height + 2 * Theme.panelPad
                opacity: root.t
                radius: Theme.panelR // 同心：面板 48 − 內距 24 = 卡片 24
                color: Theme.s1
                border { width: 1; color: Theme.s2 }
                focus: true
                Keys.onEscapePressed: root.close()
                MouseArea { anchors.fill: parent } // 點面板本身不會關掉

                Column {
                    id: col
                    x: Theme.panelPad
                    y: Theme.panelPad
                    width: parent.width - 2 * Theme.panelPad
                    // 間距（參考 iOS／Android／macOS 控制中心）：所有元件對齊同一組左右邊線；
                    // 同一組內＝方格網間距 16（水平、垂直一致），組與組之間 24（時鐘列、開關、滑桿、播放器、通知）
                    spacing: Theme.ccGap * 1.5

                    Item {
                        width: parent.width
                        height: 54
                        Row {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14
                            Digits { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(clock.date, "h:mm AP").split(" ")[0]; font.pixelSize: 40 }
                            Caption { anchors.verticalCenter: parent.verticalCenter; text: Qt.locale("en_US").toString(clock.date, "AP"); px: 14; color: Theme.fg }
                            Caption { anchors.verticalCenter: parent.verticalCenter; text: Qt.locale("en_US").toString(clock.date, "ddd d MMM") }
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
                        spacing: Theme.ccGap // 組內＝方格網間距
                    Column {
                        id: nets
                        width: parent.width
                        Row {
                            id: pills
                            width: parent.width
                            spacing: Theme.ccGap
                            Pill {
                                on: Networking.wifiEnabled
                                icon: on ? "\u{F05A9}" : "\u{F05AA}"
                                name: "Wi-Fi"
                                // 開關狀態看膠囊本身，不寫 off。有線連著時只寫 ethernet（膠囊太窄放不下兩個，Wi-Fi 連著誰展開清單看得到）
                                sub: root.wired ? "ethernet"
                                    : !on ? "" : (Networking.connectivity === NetworkConnectivity.Portal ? "sign in · " : "") + (root.net?.name ?? "not connected")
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
                        // 清單用高度展開（和通知一樣）。上方的間距放在裡面：放在 Column 會讓它瞬間跳出來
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
                                // 高度上限＝螢幕減掉面板其他部分（通知會被壓縮到 0）：網路很多時也不會把上方擠出螢幕
                                max: stage.height - 28 - 2 * Theme.panelPad - 12 - pills.height - toggles.spacing - tiles.height
                                    - col.children.filter(c => c.visible && c !== toggles && c !== notes).reduce((s, c) => s + c.height + col.spacing, 0)
                            }
                        }
                    }

                    // 圓形開關：直徑＝一格，四格一排、間距＝方格網間距；和上面跨兩格的膠囊共用同一組欄線
                    Grid {
                        id: tiles
                        width: parent.width
                        columns: 4
                        columnSpacing: Theme.ccGap
                        rowSpacing: Theme.ccGap
                        Tile { icon: "\u{F009B}"; name: "dnd"; on: Theme.state.dnd; onClicked: Theme.state.dnd = !Theme.state.dnd }
                        Tile { icon: "\u{F0594}"; name: "night"; on: Sys.night; onClicked: Sys.toggleNight() }
                        Tile { icon: "\u{F001D}"; name: "airplane"; on: Sys.air; onClicked: Sys.toggleAir() }
                        Tile { icon: "\u{F0176}"; name: "caffeine"; on: Sys.caffeine; onClicked: Sys.caffeine = !Sys.caffeine }
                        Tile { icon: on ? "\u{F036C}" : "\u{F036D}"; name: "mic"; on: Sys.micOn; onClicked: Sys.toggleMic() }
                        Tile { icon: "\u{F044A}"; name: "record"; on: Sys.rec; onClicked: { root.close(); Sys.toggleRec(); } }
                        Tile { icon: Sys.muted ? "\u{F075F}" : "\u{F057E}"; name: "sound"; on: !Sys.muted; onClicked: Sys.toggleMute() }
                        // 原本是 screenshot（截圖用 Super+Shift+S 就好），換成 Tailscale
                        Tile { icon: "\u{F0582}"; name: "tailscale"; on: Sys.ts; onClicked: Sys.toggleTs() }
                    }
                    } // toggles

                    Column {
                        width: parent.width
                        spacing: Theme.ccGap // 組內＝方格網間距
                        Slider { icon: "\u{F00E0}"; visible: Sys.hasBri; value: Sys.bri; onMoved: v => Sys.setBri(v) }
                        Slider { icon: "\u{F0379}"; visible: Sys.hasExtBri; value: Sys.extBri; marks: Sys.extMarks; onMoved: v => Sys.setExtBri(v) }
                        Slider { icon: Sys.muted ? "\u{F075F}" : "\u{F057E}"; value: Sys.muted ? 0 : Sys.vol; onMoved: v => Sys.setVol(v) }
                    }

                    // 迷你播放器：高 86、圓角 = 面板卡片 26。內外圓角同心——封面離邊 12，所以封面圓角 26 − 12 = 14；
                    // 右邊「下一首」的圓形回饋區直徑 38，上下各留 24，右邊也留 24。背景是模糊的封面，跟著卡片的圓角裁切
                    Rectangle {
                        id: mini
                        visible: !!Media.player
                        width: parent.width
                        height: Theme.ccUnit // 一格高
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
                            width: mini.height - 2 * x; height: width // 上下左都離 12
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
                        MediaControls { id: mctl; anchors { right: parent.right; rightMargin: (mini.height - 20 * 1.9) / 2; verticalCenter: parent.verticalCenter } size: 20; play: 44 }
                    }

                    Item {
                        width: parent.width
                        height: 20
                        Caption { x: 6; text: `notifications · ${Notes.list.length}` }
                        Rectangle {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            visible: Notes.list.length > 0
                            width: clr.width + 20
                            height: 26
                            radius: 13
                            color: "transparent"
                            Caption { id: clr; anchors.centerIn: parent; text: "clear all"; color: Theme.fg }
                            TapHandler { onTapped: { root.pin(); Notes.clear(); } }
                            StateLayer {}
                        }
                    }

                    // 通知卡片，新的在上；放不下就捲動
                    ListView {
                        id: notes
                        width: parent.width
                        height: Math.max(0, Math.min(shown, stage.height - 28 - 44 - y))
                        visible: shown > 0
                        // 高度隨內容平滑變化（clear all、dismiss）；上限立刻生效：上面的清單或播放器不會把上方擠出螢幕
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
                                Caption { width: parent.width; elide: Text.ElideRight; text: `${n.appName || "app"} · ${Notes.ago(n, clock.date.getTime())}`; px: 11 }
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
                            // 點擊＝執行預設動作（如果有）並移除。invoke() 會自己關掉通知，連帶這張卡片也消失——
                            // 之後只能用自己存的參照，而且只在它還存在時才 dismiss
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
    // 右緣感應條：面板疊在它上面，游標在它上面也算在面板裡
    Item {
        anchors { right: parent.right; bottom: parent.bottom }
        width: 2
        height: Math.round(parent.height * 0.8)
        HoverHandler { id: edge }
    }

    // 標題列的圓形按鈕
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
        // 跨兩格：寬 2 格＋間距、高 1 格（和圓形開關同高）
        width: 2 * Theme.ccUnit + Theme.ccGap
        height: Theme.ccUnit
        radius: height / 2
        color: on ? Theme.fg : Theme.s2
        Behavior on color { ColorAnimation { duration: Theme.t } }
        // 整顆膠囊的回饋層：放第一個，在圓形和文字下面
        StateLayer { tint: pill.on ? Theme.ink : Theme.fg }
        Rectangle {
            id: pi
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: pill.height - 2 * x // 同心：離邊 14，直徑 56
            height: width
            radius: width / 2
            color: pill.on ? Theme.ink : Theme.s3
            Icon { anchors.centerIn: parent; text: pill.icon; font.pixelSize: 22 }
            // 圓形是開關：自己一層回饋，滑過時比整顆膠囊更明顯
            StateLayer { tint: Theme.fg }
        }
        Column {
            anchors { left: pi.right; leftMargin: 12; right: parent.right; rightMargin: pi.x; verticalCenter: parent.verticalCenter } // 右邊留白＝圓形離左邊的距離
            Text { width: parent.width; elide: Text.ElideRight; text: pill.name; font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold } color: pill.on ? Theme.ink : Theme.fg }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: pill.sub
                visible: text !== ""
                font { family: Theme.ui; pixelSize: 12 }
                color: pill.on ? Theme.ink : Theme.fg
                opacity: 0.65
            }
        }
        // 不放展開箭頭：膠囊只有兩格寬，名稱需要空間；點名稱那側就會展開清單（同 iOS）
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
    // 圓形開關：開＝實心（fg）。右鍵＝menu，展開時名稱變亮
    component Tile: Column {
        id: tile
        property bool on
        property bool picked
        signal menu
        property string icon
        property string name
        signal clicked
        // 圓形＝一格（iOS 18 控制中心的 1×1 圓形模組）
        width: Theme.ccUnit
        spacing: 6
        Rectangle {
            width: Theme.ccUnit
            height: Theme.ccUnit
            radius: height / 2
            color: tile.on ? Theme.fg : Theme.s2
            Behavior on color { ColorAnimation { duration: Theme.t } }
            Icon { anchors.centerIn: parent; text: tile.icon; font.pixelSize: 26; color: tile.on ? Theme.ink : Theme.fg }
            TapHandler { onTapped: { root.pin(); tile.clicked(); } }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: { root.pin(); tile.menu(); } }
            StateLayer { tint: tile.on ? Theme.ink : Theme.fg }
        }
        Caption { anchors.horizontalCenter: parent.horizontalCenter; text: tile.name; px: 10; color: tile.picked ? Theme.fg : Theme.grey }
    }
    // 滑桿：已填滿的部分是實心膠囊＋圖示，空的部分是細線
    // marks（0…1，由小到大）不是空的 → snap 滑桿：只停在這些點上，細線上畫凸點當 checkpoint（外接螢幕的 DDC 亮度）
    component Slider: Rectangle {
        id: sl
        property real value
        property string icon
        property var marks: []
        // 換點的緩衝：要比目前的點更靠近新點這麼多（佔整條的比例）才換，拖在兩點正中間時不會來回跳
        property real buffer: 0.04
        signal moved(real v)
        readonly property bool snap: marks.length > 1
        readonly property real shown: area.pressed ? area.v : value
        function nearest(v) {
            let k = 0;
            for (let i = 1; i < marks.length; i++) if (Math.abs(marks[i] - v) < Math.abs(marks[k] - v)) k = i;
            return k;
        }
        // 膠囊右端半圓的圓心：value 停在 m 時，凸點剛好被膠囊的圓頭蓋住
        function markX(m) { return Math.max(height, width * m) - height / 2; }
        width: col.width
        height: Math.round(Theme.ccUnit * 0.7) // 56
        radius: height / 2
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
        // checkpoint：兩端不畫（左端在膠囊底下，右端在數值框底下）
        Repeater {
            model: sl.snap ? sl.marks.slice(1, -1) : []
            Rectangle {
                required property real modelData
                x: sl.markX(modelData) - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: Theme.mute
            }
        }
        Rectangle {
            width: Math.max(height, sl.width * sl.shown)
            height: parent.height
            radius: height / 2
            color: Theme.fg
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: sl.icon; font.pixelSize: 21; color: Theme.ink }
        }
        Rectangle {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: val.width + 16
            height: val.height + 8
            radius: Theme.inner(sl.radius, (sl.height - height) / 2) // 同心：滑桿圓角 − 上下間距
            color: Theme.s2
            Caption { id: val; anchors.centerIn: parent; text: Math.round(sl.shown * 100) }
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
            // snap：按下直接跳到最近的點；拖曳時要越過 buffer 才換點，而且只在換點時送出（DDC 一次寫入要 60ms）
            property int idx: 0
            function snapTo(x, sticky) {
                const raw = Math.max(0, Math.min(1, x / width));
                let k = sl.nearest(raw);
                if (sticky && k !== idx && Math.abs(raw - sl.marks[idx]) - Math.abs(raw - sl.marks[k]) < sl.buffer) k = idx;
                if (sticky && k === idx) return;
                idx = k;
                v = sl.marks[k];
                sl.moved(v);
            }
            // 放開時才固定：從右緣探出的面板一固定就會拿到鍵盤（None → Exclusive），Hyprland 這時會
            // 放掉所有滑鼠按鍵——探出後的第一次拖曳會拖到點擊處就中斷
            onPressed: e => sl.snap ? snapTo(e.x, false) : set(e.x)
            onPositionChanged: e => sl.snap ? snapTo(e.x, true) : set(e.x)
            onReleased: root.pin()
            // 滾輪：一格＝5%；觸控板（有手勢階段，滾輪沒有）慢 4 倍，否則一滑就半條。
            // 累積到 2% 才送：觸控板的小步會被亮度的四捨五入吃掉，而且每步都會呼叫 brightnessctl。
            // 不固定面板：捲動不是點擊，探出的面板照樣自己收起、不搶鍵盤。方向跟手指一致，
            // 同 Qt 的 Slider：自然捲動（inverted）不反轉，往右、往前推＝變大
            onWheel: e => {
                wacc += (e.inverted ? -1 : 1) * (e.angleDelta.y || -e.angleDelta.x) / 120 * 0.05 * (e.phase === Qt.NoScrollPhase ? 1 : 0.25);
                // snap：累積滿一格滾輪（5%）才跳一個點；數值不在點上時（螢幕自己的按鈕改過）跳到該方向的下一個點
                if (sl.snap) {
                    if (Math.abs(wacc) < 0.05)
                        return;
                    const e = 1e-3;
                    const next = wacc > 0 ? sl.marks.find(m => m > sl.value + e) : sl.marks.slice().reverse().find(m => m < sl.value - e);
                    wacc = 0;
                    if (next !== undefined) sl.moved(next);
                    return;
                }
                if (Math.abs(wacc) < 0.02)
                    return;
                sl.moved(Math.max(0, Math.min(1, sl.shown + wacc)));
                wacc = 0;
            }
        }
    }
}
