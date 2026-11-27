import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs
import qs.components

// bar 聲音圖示的懸浮選單。內容照 Caelestia 設定裡的 Audio 頁（它 bar 上滑過聲音沒有東西，設定頁才有）：
// 輸出：音量、靜音、裝置清單（點了切換預設輸出）；輸入：同上；各 app 的音量。最下面開 pavucontrol。
// 外觀照 glyph：滑桿是「填滿的實心膠囊＋細線」、清單列是圓形圖示＋名稱，目前的裝置圓形是實心。
// 位置與動畫和其他 bar 選單一樣
PanelWindow {
    id: root

    property bool open: false
    property real anchorY: 0
    readonly property bool hovered: cardHov.hovered
    signal touched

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
        width: 380
        // 太高就捲動，不超出螢幕
        readonly property real want: Math.min(body.height + 2 * Theme.popPad + Theme.textTop, root.height - 28)
        height: want
        y: Math.max(14, Math.min(root.anchorY - want / 2, root.height - want - 14))
        Behavior on y { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        Behavior on height { enabled: root.settled; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        clip: true
        radius: 20 + Theme.popPad // 同心：左下設定按鈕（圓角 20）＋ 內距 20
        color: Theme.s1
        border { width: 1; color: Theme.s2 }
        opacity: root.t
        transform: Translate { x: -16 * (1 - root.t) }
        HoverHandler { id: cardHov }

        Flickable {
            anchors.fill: parent
            anchors.margins: Theme.popPad
            anchors.topMargin: Theme.popPad + Theme.textTop // 最上面是「output」文字標題
            contentHeight: body.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: body
                width: parent.width
                spacing: 10

                // ---- 輸出 ----
                Head { text: "output" }
                VolRow {
                    node: root.sink
                    icon: root.volIcon(root.sink?.audio?.volume ?? 0, root.sink?.audio?.muted ?? false)
                }
                Repeater {
                    model: root.sinks
                    Dev { required property var modelData; node: modelData; out: true }
                }

                Gap {}

                // ---- 輸入 ----
                Head { text: "input" }
                VolRow {
                    node: root.source
                    icon: root.source?.audio?.muted ? "\u{F036D}" : "\u{F036C}"
                }
                Repeater {
                    model: root.sources
                    Dev { required property var modelData; node: modelData; out: false }
                }

                // ---- 各 app ----
                Gap { visible: root.apps.length > 0 }
                Head { visible: root.apps.length > 0; text: `apps · ${root.apps.length}` }
                Repeater {
                    model: root.apps
                    Column {
                        id: app
                        required property var modelData
                        width: body.width
                        spacing: 6
                        Text {
                            x: 4
                            width: parent.width - 8
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: root.appName(app.modelData)
                            font { family: Theme.ui; pixelSize: 12 }
                            color: Theme.grey
                        }
                        VolRow {
                            node: app.modelData
                            small: true
                            icon: root.volIcon(app.modelData?.audio?.volume ?? 0, app.modelData?.audio?.muted ?? false)
                        }
                    }
                }

                Gap {}

                // ---- 最下面：音訊設定 ----
                Rectangle {
                    width: setRow.width + 32
                    height: 40
                    radius: 20
                    color: Theme.sec
                    opacity: setHov.hovered ? 0.85 : 1
                    Row {
                        id: setRow
                        anchors.centerIn: parent
                        spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F0493}"; font.pixelSize: 17; color: Theme.onSec }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Sound settings"; font { family: Theme.ui; pixelSize: 14 } color: Theme.onSec }
                    }
                    HoverHandler { id: setHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { root.touched(); Quickshell.execDetached(["pavucontrol"]); root.open = false; } }
                }
            }
        }
    }

    // 小標題（glyph 的 Lb）
    component Head: Lb { x: 4; topPadding: 2 }
    component Gap: Item { width: 1; height: 4 }

    // 音量列：左邊靜音鈕，右邊滑桿（填滿的實心膠囊、空的部分是細線，數字在右邊）。滾輪也能調
    component VolRow: Item {
        id: vr
        property var node
        property string icon
        property bool small: false
        readonly property bool muted: node?.audio?.muted ?? true
        readonly property real vol: node?.audio?.volume ?? 0
        width: body.width
        height: small ? 36 : 48

        Rectangle {
            id: mute
            width: vr.height; height: vr.height; radius: vr.height / 2
            color: vr.muted ? Theme.s2 : Theme.fg
            Behavior on color { ColorAnimation { duration: Theme.t } }
            Icon { anchors.centerIn: parent; text: vr.icon; font.pixelSize: vr.small ? 16 : 20; color: vr.muted ? Theme.mute : Theme.ink }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { root.touched(); if (vr.node?.audio) vr.node.audio.muted = !vr.node.audio.muted; } }
        }
        Rectangle {
            id: track
            anchors { left: mute.right; leftMargin: 10; right: parent.right; verticalCenter: parent.verticalCenter }
            height: vr.height
            radius: height / 2
            color: Theme.s2
            readonly property real shown: area.pressed ? area.v : Math.min(1, vr.vol)
            Rectangle {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 32
                height: 2; radius: 1
                color: Theme.mute
                opacity: 0.6
            }
            Rectangle {
                width: Math.max(height, parent.width * track.shown)
                height: parent.height
                radius: height / 2
                color: vr.muted ? Theme.s3 : Theme.fg
                Behavior on color { ColorAnimation { duration: Theme.t } }
            }
            Text {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                text: Math.round(vr.vol * 100)
                font { family: Theme.ui; pixelSize: vr.small ? 11 : 12; weight: Font.Bold }
                color: track.shown > 0.85 ? Theme.ink : Theme.grey
            }
            MouseArea {
                id: area
                property real v
                property real wacc: 0
                anchors.fill: parent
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

    // 裝置列：圓形圖示＋名稱；目前的預設裝置圓形是實心、名稱亮。點了切換（Caelestia 的 AudioDeviceList）
    component Dev: Rectangle {
        id: dv
        property var node
        property bool out
        readonly property bool current: node === (out ? root.sink : root.source)
        width: body.width
        height: 46
        radius: 23
        color: dvHov.hovered && !current ? Theme.s2 : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            id: dot
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: 36; height: 36; radius: 18
            color: dv.current ? Theme.fg : Theme.s2
            Icon { anchors.centerIn: parent; text: root.devIcon(dv.node, dv.out); font.pixelSize: 17; color: dv.current ? Theme.ink : Theme.fg }
        }
        Text {
            anchors { left: dot.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: root.label(dv.node)
            font { family: Theme.ui; pixelSize: 13; weight: dv.current ? Font.Bold : Font.Normal }
            color: dv.current ? Theme.fg : Theme.grey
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
}
