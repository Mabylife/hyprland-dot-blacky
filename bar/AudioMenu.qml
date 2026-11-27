import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs
import qs.components

// bar 聲音圖示的懸浮選單。內容照 Caelestia 設定裡的 Audio 頁（它 bar 上滑過聲音沒有東西，設定頁才有）：
// 輸出：音量、靜音、裝置清單（點了切換預設輸出）；輸入：同上；各 app 的音量。最下面開 pavucontrol。
// 外觀和 Wi-Fi／藍牙選單同一套：標題列（圖示、名稱、目前裝置、開關＝靜音）、
// 每段一張卡片（和 Wi-Fi 清單同款：外框 28、內距 12、標題離上左 18）、裝置列是圓角方形圖示＋名稱，最下面設定鈕。
// 位置與動畫和其他 bar 選單一樣
PanelWindow {
    id: root

    property bool open: false
    property real anchorY: 0
    readonly property bool hovered: cardHov.hovered
    signal touched

    // 卡片內的同心圓角（同 Wi-Fi 清單 Picker）：外框 28、內距 12 → 列 16 → 圖示 10
    readonly property real cardR: 28
    readonly property real cardPad: 12
    readonly property real rowR: Theme.inner(cardR, cardPad)
    readonly property real iconR: Theme.inner(rowR, 6)

    // ---- Pipewire：裝置分類同 Caelestia 的 Audio service；app 只列在播放的（不列錄音） ----
    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => !n.isStream && n.isSink && n.audio)
    readonly property var sources: nodes.filter(n => !n.isStream && !n.isSink && n.audio)
    readonly property var apps: nodes.filter(n => n.isStream && n.audio && !n.isSink)
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source, ...root.sinks, ...root.sources, ...root.apps].filter(n => n) }

    function label(n) { return n?.description || n?.nickname || n?.name || "unknown"; }
    function appName(n) { return n?.properties?.["application.name"] || n?.description || n?.name || "app"; }
    // 圖示：先看 PipeWire 的裝置類型（device.form-factor、device.icon-name），沒有才從名稱猜
    function devIcon(n, out) {
        const pr = n?.properties ?? {};
        const d = [label(n), n?.name, pr["device.form-factor"], pr["device.form_factor"], pr["device.icon-name"], pr["device.icon_name"], pr["device.bus"]]
            .filter(x => x).join(" ").toLowerCase();
        // USB 音訊裝置大多是耳機（例如 HyperX：PipeWire 沒給 form-factor，只知道走 usb）
        if (!out) return /headset|bluez|bluetooth|airpods|buds|usb/.test(d) ? "\u{F02CE}" : "\u{F036C}";
        return /hdmi|displayport|monitor/.test(d) ? "\u{F0379}" : /headphone|headset|airpods|buds|bluez|bluetooth|usb/.test(d) ? "\u{F02CB}" : "\u{F04C3}";
    }
    function volIcon(v, muted) { return muted || v <= 0 ? "\u{F075F}" : v < 0.34 ? "\u{F057F}" : v < 0.67 ? "\u{F0580}" : "\u{F057E}"; }
    function setVol(n, v) { if (n?.audio) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1.5, v)); } }

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0
    readonly property bool settled: open && t === 1

    anchors { left: true; top: true; bottom: true }
    margins.left: 14
    mask: Region { item: card }
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "blacky-audiomenu"
    implicitWidth: card.width + 20
    color: "transparent"

    Rectangle {
        id: card
        width: 360
        // 太高就捲動，不超出螢幕
        readonly property real want: Math.min(body.height + 2 * Theme.popPad, root.height - 28)
        height: want
        y: Math.max(14, Math.min(root.anchorY - want / 2, root.height - want - 14))
        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: 20 + Theme.popPad // 同心：左下設定按鈕（圓角 20）＋ 內距 20（同 Wi-Fi／藍牙選單）
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }

        Flickable {
            anchors.fill: parent
            anchors.margins: Theme.popPad
            contentHeight: body.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: body
                width: parent.width
                spacing: 14 // 同 Wi-Fi／藍牙選單

                // ---- 標題列：和 Wi-Fi／藍牙同款。開關＝聲音開／靜音 ----
                Item {
                    width: parent.width
                    height: 44
                    readonly property bool on: !(root.sink?.audio?.muted ?? true)
                    Rectangle {
                        id: badge
                        width: 44; height: 44; radius: 22
                        color: parent.on ? Theme.fg : Theme.s2
                        Behavior on color { ColorAnimation { duration: Theme.t } }
                        Icon {
                            anchors.centerIn: parent
                            text: root.volIcon(root.sink?.audio?.volume ?? 0, !parent.parent.on)
                            font.pixelSize: 20
                            color: parent.parent.on ? Theme.ink : Theme.fg
                        }
                    }
                    Column {
                        anchors { left: badge.right; leftMargin: 14; right: msw.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text { text: "Sound"; font { family: Theme.ui; pixelSize: 16; weight: Font.Bold } color: Theme.fg }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: root.label(root.sink)
                            font { family: Theme.ui; pixelSize: 12 }
                            color: Theme.grey
                        }
                    }
                    Switch {
                        id: msw
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        on: parent.on
                        onToggled: { root.touched(); if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted; }
                    }
                }

                // ---- 輸出 ----
                Section {
                    head: "output"
                    VolRow { node: root.sink; icon: root.volIcon(root.sink?.audio?.volume ?? 0, root.sink?.audio?.muted ?? false) }
                    Repeater {
                        model: root.sinks
                        Dev { required property var modelData; node: modelData; out: true }
                    }
                }

                // ---- 輸入 ----
                Section {
                    head: "input"
                    VolRow { node: root.source; icon: root.source?.audio?.muted ? "\u{F036D}" : "\u{F036C}" }
                    Repeater {
                        model: root.sources
                        Dev { required property var modelData; node: modelData; out: false }
                    }
                }

                // ---- 各 app ----
                Section {
                    visible: root.apps.length > 0
                    head: `apps · ${root.apps.length}`
                    Repeater {
                        model: root.apps
                        Column {
                            id: app
                            required property var modelData
                            width: parent.width
                            spacing: 6
                            Text {
                                x: 6
                                width: parent.width - 12
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                text: root.appName(app.modelData)
                                font { family: Theme.ui; pixelSize: 12 }
                                color: Theme.grey
                            }
                            VolRow { node: app.modelData; icon: root.volIcon(app.modelData?.audio?.volume ?? 0, app.modelData?.audio?.muted ?? false) }
                        }
                    }
                }

                // ---- 設定（同 Wi-Fi／藍牙選單） ----
                Rectangle {
                    width: setRow.width + 32
                    height: 40
                    radius: 20
                    color: Theme.sec
                    Row {
                        id: setRow
                        anchors.centerIn: parent
                        spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0493}"; font.pixelSize: 17; color: Theme.onSec }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Sound settings"; font { family: Theme.ui; pixelSize: 14 } color: Theme.onSec }
                    }
                    TapHandler { onTapped: { root.touched(); Quickshell.execDetached(["pavucontrol"]); root.open = false; } }
                    StateLayer { tint: Theme.onSec }
                }
            }
        }
    }

    // 一段（卡片）：和 Wi-Fi 清單同款，標題離上、左 18（= 內距 12 ＋ 6），標題到第一列 16
    component Section: Rectangle {
        id: sec
        property string head
        default property alias content: inner.data
        width: body.width
        height: col.height + 2 * root.cardPad
        radius: root.cardR
        color: Theme.s2
        Column {
            id: col
            x: root.cardPad
            y: root.cardPad
            width: parent.width - 2 * root.cardPad
            spacing: 4
            Item {
                width: parent.width
                height: hd.implicitHeight + 12
                Lb { id: hd; x: 6; y: 6; text: sec.head }
            }
            Column { id: inner; width: parent.width; spacing: 4 }
        }
    }

    // 音量列：左邊靜音鈕（圓角方形 44，同裝置圖示），右邊滑桿（同心：列圓角 16）。滾輪也能調
    component VolRow: Item {
        id: vr
        property var node
        property string icon
        readonly property bool muted: node?.audio?.muted ?? true
        readonly property real vol: node?.audio?.volume ?? 0
        width: parent ? parent.width : 0
        height: 56

        Rectangle {
            id: mute
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 44; height: 44; radius: root.iconR
            color: vr.muted ? Theme.s3 : Theme.fg
            Behavior on color { ColorAnimation { duration: Theme.t } }
            Icon { anchors.centerIn: parent; text: vr.icon; font.pixelSize: 19; color: vr.muted ? Theme.grey : Theme.ink }
            TapHandler { onTapped: { root.touched(); if (vr.node?.audio) vr.node.audio.muted = !vr.node.audio.muted; } }
            StateLayer { tint: vr.muted ? Theme.fg : Theme.ink }
        }
        Rectangle {
            id: track
            anchors { left: mute.right; leftMargin: 10; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
            height: 44
            radius: root.iconR
            color: Theme.s3
            readonly property real shown: area.pressed ? area.v : Math.min(1, vr.vol)
            Rectangle {
                width: Math.max(root.iconR * 2, parent.width * track.shown)
                height: parent.height
                radius: root.iconR
                color: vr.muted ? Theme.mute : Theme.fg
                Behavior on color { ColorAnimation { duration: Theme.t } }
            }
            Text {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: Math.round(vr.vol * 100)
                font { family: Theme.ui; pixelSize: 12; weight: Font.Bold }
                color: track.shown > 0.85 ? Theme.ink : Theme.grey
            }
            StateLayer {}
            MouseArea {
                id: area
                property real v
                property real wacc: 0
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function set(x) { v = Math.max(0, Math.min(1, x / width)); root.setVol(vr.node, v); }
                onPressed: e => { root.touched(); set(e.x); }
                onPositionChanged: e => set(e.x)
                onWheel: e => {
                    wacc += (e.inverted ? -1 : 1) * (e.angleDelta.y || -e.angleDelta.x) / 120 * 0.05 * (e.phase === Qt.NoScrollPhase ? 1 : 0.25);
                    if (Math.abs(wacc) < 0.02) return;
                    root.setVol(vr.node, Math.min(1, vr.vol) + wacc);
                    wacc = 0;
                }
            }
        }
    }

    // 裝置列：和 Wi-Fi 的網路列同款（高 56、圓角 16、圓角方形圖示 44）。目前的裝置圖示實心、名稱粗體
    component Dev: Rectangle {
        id: dv
        property var node
        property bool out
        readonly property bool current: node === (out ? root.sink : root.source)
        width: parent ? parent.width : 0
        height: 56
        radius: root.rowR
        color: dvHov.hovered && !current ? Theme.s3 : Theme.clear(Theme.s3)
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            id: ic
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 44; height: 44; radius: root.iconR
            color: dv.current ? Theme.fg : Theme.s3
            Icon { anchors.centerIn: parent; text: root.devIcon(dv.node, dv.out); font.pixelSize: 19; color: dv.current ? Theme.ink : Theme.fg }
        }
        Column {
            anchors { left: ic.right; leftMargin: 14; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.label(dv.node)
                font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold }
                color: Theme.fg
            }
            Lb { px: 10; text: dv.current ? "in use" : "switch" }
        }
        HoverHandler { id: dvHov; cursorShape: dv.current ? Qt.ArrowCursor : Qt.PointingHandCursor }
        TapHandler {
            onTapped: {
                root.touched();
                if (dv.out) Pipewire.preferredDefaultAudioSink = dv.node;
                else Pipewire.preferredDefaultAudioSource = dv.node;
            }
        }
    }

    // 開關：和 Wi-Fi／藍牙選單同款
    component Switch: Rectangle {
        id: s
        property bool on
        signal toggled
        width: 52; height: 30; radius: 15
        color: on ? Theme.accent : Theme.clear(Theme.accent)
        border { width: on ? 0 : 1.5; color: Theme.mute }
        Behavior on color { ColorAnimation { duration: Theme.t } }
        Rectangle {
            width: 22; height: 22; radius: 11
            anchors.verticalCenter: parent.verticalCenter
            x: s.on ? parent.width - width - 4 : 4
            color: s.on ? Theme.on(Theme.accent) : Theme.mute
            Behavior on x { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: s.toggled() }
    }
}
