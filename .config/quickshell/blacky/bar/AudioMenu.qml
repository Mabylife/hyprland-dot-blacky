import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs
import qs.components

// bar 聲音圖示的懸浮選單。內容照 Caelestia 設定裡的 Audio 頁（它 bar 上滑過聲音沒有東西，設定頁才有）：
// 輸出：音量、靜音、裝置清單（點了切換預設輸出）；輸入：同上；各 app 的音量。
// 外觀和 Wi-Fi／藍牙選單同一套：標題列（圖示、名稱、目前裝置、開關＝靜音）、
// 每段一張卡片（和 Wi-Fi 清單同款：外框 28、內距 12、標題離上左 18）、裝置列是圓角方形圖示＋名稱。
// 位置與動畫和其他 bar 選單一樣
Popout {
    id: root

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

    // 視窗骨架、位置、動畫在 components/Popout.qml；太高時 Popout 會限制高度、這裡的內容可捲動
    name: "audiomenu"
    cardWidth: 360
    contentHeight: body.height + 2 * Theme.popPad
    cardRadius: 28 + Theme.popPad // 同心：最下面的卡片（圓角 28）＋ 內距 20（同 Wi-Fi／藍牙選單）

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
                Caption { id: hd; x: 6; y: 6; text: sec.head }
            }
            Column { id: inner; width: parent.width; spacing: 4 }
        }
    }

    // 音量列：和控制中心的滑桿同一個設計——膠囊滑軌、填滿的部分是實心膠囊、圖示在膠囊裡、空的部分一條細線、
    // 數字只在滑過／拖曳時出現。間距照裝置列：列高 56、膠囊高 44、左右各離 6（和下面裝置圖示左緣對齊）。
    // 點圖示那一格＝靜音開關，其他地方點或拖＝調音量；滾輪也能調
    component VolRow: Item {
        id: vr
        property var node
        property string icon
        readonly property bool muted: node?.audio?.muted ?? true
        readonly property real vol: node?.audio?.volume ?? 0
        width: parent ? parent.width : 0
        height: 56

        Rectangle {
            id: track
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 12
            height: 44
            radius: height / 2
            color: Theme.s3
            readonly property real shown: area.pressed && !area.onIcon ? area.v : Math.min(1, vr.vol)
            Rectangle {
                x: track.height / 2
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - track.height
                height: 2; radius: 1
                color: Theme.mute
                opacity: 0.6
            }
            Rectangle {
                width: Math.max(height, parent.width * track.shown)
                height: parent.height
                radius: height / 2
                color: vr.muted ? Theme.mute : Theme.fg
                Behavior on color { ColorAnimation { duration: Theme.t } }
                Icon { x: 14; anchors.verticalCenter: parent.verticalCenter; text: vr.icon; font.pixelSize: 18; color: Theme.ink }
            }
            // 數字：只在滑過、拖曳時出現（同控制中心）
            Rectangle {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: num.width + 14
                height: num.height + 8
                radius: Theme.inner(track.radius, (track.height - height) / 2) // 同心：滑軌圓角 − 上下間距
                color: Theme.s2
                opacity: area.pressed || st.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                Caption { id: num; anchors.centerIn: parent; text: Math.round(vr.vol * 100) }
            }
            StateLayer { id: st }
            MouseArea {
                id: area
                property real v
                property real wacc: 0
                property bool onIcon: false
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function set(x) { v = Math.max(0, Math.min(1, x / width)); root.setVol(vr.node, v); }
                onPressed: e => {
                    root.touched();
                    onIcon = e.x < track.height; // 圖示那一格：靜音開關
                    if (onIcon) { if (vr.node?.audio) vr.node.audio.muted = !vr.node.audio.muted; }
                    else set(e.x);
                }
                onPositionChanged: e => { if (!onIcon) set(e.x); }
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
                font { family: Theme.ui; pixelSize: 15; weight: dv.current ? Font.Bold : Font.Normal }
                color: dv.current ? Theme.fg : Theme.grey
            }
            // 不加 in use／switch：目前的裝置已經用實心圖示＋粗體表示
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
