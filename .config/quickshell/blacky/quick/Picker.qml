import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import qs
import qs.components
import qs.services

// Wi-Fi／藍牙清單（控制中心膠囊、bar 的選單共用）。網路：點了連線／中斷，沒存過的加密網路會出現密碼欄。
// 裝置：已配對的點了連線／中斷，沒配對的點了配對。只有清單開著時才掃描
Rectangle {
    id: root
    property string kind // "wifi" | "bt" | ""（關閉）
    signal touched       // 點了清單裡任何東西（控制中心會因此固定不收）
    signal portalRequested

    readonly property bool open: kind === "wifi" || kind === "bt"
    // 目前顯示哪一種：關閉時保留，讓清單收合的動畫期間內容不會突然清空
    property string shown
    onVisibleChanged: if (!visible) shown = ""
    readonly property bool isWifi: shown === "wifi"
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool on: isWifi ? Networking.wifiEnabled : bt?.enabled ?? false
    // 有線：插著網路線時排在 Wi-Fi 清單最上面（Wi-Fi 關著也列）。bar 的選單有自己的 Ethernet 標題列，所以關掉
    property bool showWired: true
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && (d.connected || d.hasLink)) ?? null
    // 需要登入頁的網路：點已連線的那一列會重新打開登入頁
    readonly property bool portal: Networking.connectivity === NetworkConnectivity.Portal

    property var ask: null // 要輸入密碼的網路
    // 要忘記的網路／裝置：破壞性動作放第二層（「⋯」或右鍵）＋確認，照 iOS／macOS 的做法
    property var confirm: null
    // 配對成功後才設為信任，不是之前：BlueZ 讓信任的裝置不經詢問就能連進來，若取消配對
    // 的陌生「耳機」先被信任就危險了。信任後會自動重連（例如耳機從盒子拿出來）
    property var pend: null
    Connections {
        target: root.pend
        function onPairedChanged() { if (root.pend.paired) { root.pend.trusted = true; root.pend = null; } }
    }
    property string err
    // 用 kind 而不是 open：open 對這個訊號的綁定可能還沒更新，第一次打開會顯示成藍牙
    onKindChanged: { if (kind === "wifi" || kind === "bt") shown = kind; ask = null; confirm = null; err = ""; fl.contentY = 0; }
    onAskChanged: {
        pw.clear();
        if (ask) Qt.callLater(revealPassword);
        else {
            fl.contentY = 0;
            if (pw.activeFocus) root.forceActiveFocus();
        }
    }
    function revealPassword() {
        if (ask && visible) fl.contentY = Math.max(0, fl.contentHeight - fl.height);
    }

    // 掃描開關統一交給 WifiScan（不要在這裡直接 Binding scannerEnabled，見 services/WifiScan.qml）
    readonly property bool wantsScan: kind === "wifi" && on
    onWantsScanChanged: WifiScan.hold(root, wantsScan)
    Component.onCompleted: if (wantsScan) WifiScan.hold(root, true)
    Component.onDestruction: WifiScan.hold(root, false)
    // 藍牙搜尋：控制中心裡開著清單就自動搜尋；bar 的藍牙選單有自己的「Discovering」開關（autoDiscover: false）
    property bool autoDiscover: true
    Binding { when: root.autoDiscover && root.kind === "bt" && root.on; target: root.bt; property: "discovering"; value: true }
    // Wi-Fi 立刻重新掃描（Caelestia 的 Rescan networks）：nmcli 觸發，圖示轉 4 秒
    property bool rescanning: false
    function rescan() { touched(); rescanning = true; Quickshell.execDetached(["nmcli", "device", "wifi", "rescan"]); rescanT.restart(); }
    Timer { id: rescanT; interval: 4000; onTriggered: root.rescanning = false }
    readonly property int btConnected: devs.filter(d => d.connected).length

    // 排序：已連線 → 已存過 → 訊號強。輸入密碼時只留那一個網路，重新排序才不會吃掉打到一半的字
    readonly property var nets: !isWifi || !wifi ? [] : wifi.networks.values.filter(n => n.name)
        .sort((a, b) => b.connected - a.connected || b.known - a.known || b.signalStrength - a.signalStrength).slice(0, 20) // 照 Caelestia 列全部（上限 20，超出可捲動）
    // 沒有名字（只有位址）的裝置是雜訊，不列
    readonly property var devs: shown !== "bt" || !bt ? [] : bt.devices.values.filter(d => d.paired || d.deviceName)
        .sort((a, b) => b.connected - a.connected || b.paired - a.paired).slice(0, 20)
    readonly property var rows: !on ? [] : ask ? [ask] : confirm ? [confirm] : isWifi ? nets : devs

    function bars(n) {
        const lock = n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
        const i = Math.min(3, Math.floor(n.signalStrength * 4));
        return (lock ? ["\u{F0920}", "\u{F0923}", "\u{F0926}", "\u{F0929}"] : ["\u{F091F}", "\u{F0922}", "\u{F0925}", "\u{F0928}"])[i];
    }
    function btIcon(i) {
        return /audio|head/.test(i) ? "\u{F02CB}" : /mouse/.test(i) ? "\u{F037D}" : /keyboard/.test(i) ? "\u{F030C}" : /phone/.test(i) ? "\u{F03F2}" : "\u{F00AF}";
    }
    // 企業網路（EAP）不支援，只支援 PSK 密碼；需要時用 nm-connection-editor
    function tap(o) {
        touched();
        err = "";
        if (!isWifi) {
            if (o.pairing) {
                if (pend === o) pend = null;
                return o.cancelPair();
            }
            if (!o.paired) { pend = o; return o.pair(); }
            return o.connected ? o.disconnect() : o.connect();
        }
        if (o.connected) return portal ? portalRequested() : o.disconnect();
        if (o.known || o.security === WifiSecurityType.Open || o.security === WifiSecurityType.Owe) return o.connect();
        ask = o;
    }

    // 高度上限由外層決定：超過就在清單裡捲動，不把面板撐出螢幕
    property real max: Infinity
    // 同心圓角由外往內：外框 28、內距 12 → 每一列 16 → 列裡的圖示（離列邊 6）10，圖示是圓角方形
    readonly property real pad: 12
    readonly property real rowR: Theme.inner(radius, pad)
    readonly property real iconR: Theme.inner(rowR, 6)
    height: Math.max(0, Math.min(list.height + 2 * pad, max))
    radius: 28
    color: Theme.s2

    Flickable {
        id: fl
        x: root.pad
        y: root.pad
        width: parent.width - 2 * root.pad
        height: Math.max(0, parent.height - 2 * root.pad)
        contentHeight: list.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: list
            width: fl.width
            spacing: 4

            // 標題：和內容共用同一組內距——文字離外框上緣、左緣都是 18（= 內距 12 ＋ 列裡圖示的 6），
            // 和圖示左緣對齊；標題到第一列圖示是 16（下面留 6 ＋ 欄距 4 ＋ 列裡 6）
            Item {
                width: parent.width
                height: hdr.implicitHeight + 12
                Caption {
                    id: hdr
                    x: 6
                    y: 6
                    text: !root.on ? `${root.isWifi ? "wi-fi" : "bluetooth"} · off`
                        : root.ask ? "password"
                        : root.confirm ? (root.isWifi ? "forget network" : "forget device")
                        : root.isWifi ? `networks · ${root.nets.length}` : `devices · ${root.devs.length}` + (root.btConnected ? ` · ${root.btConnected} connected` : "") + (root.bt?.discovering ? " · searching" : "")
                }
                Caption {
                    anchors { right: parent.right; verticalCenter: hdr.verticalCenter }
                    rightPadding: 6
                    width: Math.min(implicitWidth, parent.width * 0.6)
                    elide: Text.ElideRight
                    visible: !!root.err || !!root.ask || !!root.confirm
                    text: root.err || "cancel"
                    color: Theme.fg
                    TapHandler { onTapped: { root.touched(); root.err = ""; root.ask = null; root.confirm = null; } }
                }
                // Wi-Fi：立刻重新掃描（Caelestia 的 Rescan networks），掃描中圖示轉
                Rectangle {
                    visible: root.isWifi && root.on && !root.ask && !root.confirm && !root.err
                    anchors { right: parent.right; verticalCenter: hdr.verticalCenter }
                    width: rsRow.width + 20
                    height: 26
                    radius: 13
                    color: "transparent"
                    Row {
                        id: rsRow
                        anchors.centerIn: parent
                        spacing: 6
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u{F0450}"
                            font.pixelSize: 14
                            RotationAnimation on rotation { running: root.rescanning; loops: Animation.Infinite; from: 0; to: 360; duration: 900; onRunningChanged: if (!running) parent.rotation = 0 }
                        }
                        Caption { anchors.verticalCenter: parent.verticalCenter; text: root.rescanning ? "scanning" : "rescan"; color: Theme.fg }
                    }
                    TapHandler { enabled: !root.rescanning; onTapped: root.rescan() }
                    StateLayer { visible: !root.rescanning }
                }
            }

            // 有線那一列：長得和網路列一樣；點了連線／中斷（同 Wi-Fi 列的行為）
            Rectangle {
                id: wr
                readonly property var d: root.wired
                readonly property bool on: d?.connected ?? false
                readonly property bool busy: d?.state === ConnectionState.Connecting || d?.state === ConnectionState.Disconnecting
                visible: root.showWired && root.isWifi && !!d && !root.ask && !root.confirm
                width: list.width
                height: 56
                radius: root.rowR
                color: wHov.hovered ? Theme.s3 : Theme.clear(Theme.s3)
                Rectangle {
                    id: wIc
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 44
                    radius: root.iconR
                    color: wr.on ? Theme.fg : Theme.s3
                    Icon {
                        anchors.centerIn: parent
                        text: "\u{F0200}"
                        font.pixelSize: 22 // 實心方塊比其他開放形狀的圖示看起來小，放大約 1.15 倍
                        color: wr.on ? Theme.ink : Theme.fg
                        SequentialAnimation on opacity {
                            running: wr.busy
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) parent.opacity = 1
                            NumberAnimation { to: 0.25; duration: 450 }
                            NumberAnimation { to: 1; duration: 450 }
                        }
                    }
                }
                Column {
                    anchors { left: wIc.right; leftMargin: 14; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    Text { text: "Ethernet"; font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold } color: Theme.fg }
                    Caption {
                        px: 10
                        // linkSpeed 是 Mbps；USB 網卡常常回報 0，那就不寫
                        readonly property int mbps: wr.d?.linkSpeed ?? 0
                        visible: text !== ""
                        text: wr.busy ? "connecting" : !wr.on ? "not connected"
                            : mbps >= 1000 ? `${mbps / 1000} Gbps` : mbps > 0 ? `${mbps} Mbps` : ""
                    }
                }
                HoverHandler { id: wHov; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        root.touched();
                        const n = wr.d?.network;
                        if (n) { if (n.connected) n.disconnect(); else n.connect(); }
                    }
                }
            }

            Repeater {
                model: root.rows
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property var o: modelData
                    readonly property bool on: o.connected
                    readonly property bool busy: root.isWifi ? o.stateChanging : o.pairing || o.state === BluetoothDeviceState.Connecting || o.state === BluetoothDeviceState.Disconnecting
                    width: list.width
                    height: 56
                    radius: root.rowR
                    color: hov.hovered ? Theme.s3 : Theme.clear(Theme.s3)

                    Rectangle {
                        id: ic
                        x: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: 44
                        radius: root.iconR
                        color: row.on ? Theme.fg : Theme.s3
                        Icon {
                            anchors.centerIn: parent
                            text: root.isWifi ? root.bars(row.o) : root.btIcon(row.o.icon)
                            font.pixelSize: 19
                            color: row.on ? Theme.ink : Theme.fg
                            // 連線中：圖示呼吸閃爍
                            SequentialAnimation on opacity {
                                running: row.busy
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) parent.opacity = 1
                                NumberAnimation { to: 0.25; duration: 450 }
                                NumberAnimation { to: 1; duration: 450 }
                            }
                        }
                    }
                    // 「⋯」更多：滑過已存的網路／已配對的裝置才出現，點了才進到「忘記」確認（不直接刪）。
                    // 和左邊圖示同尺寸、同圓角
                    readonly property bool forgettable: !!(row.o.known || row.o.paired) && !row.busy // Wi-Fi 沒有 paired，不轉 bool 會是 undefined
                    Rectangle {
                        id: fg
                        visible: row.forgettable && hov.hovered && !root.confirm
                        anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                        width: 44; height: 44
                        radius: root.iconR
                        color: Theme.s2
                        Icon { anchors.centerIn: parent; text: "\u{F01D8}"; font.pixelSize: 20; color: Theme.grey }
                        TapHandler { onTapped: { root.touched(); root.confirm = row.o; } }
                        StateLayer {}
                    }
                    Column {
                        anchors { left: ic.right; leftMargin: 14; right: fg.visible ? fg.left : parent.right; rightMargin: fg.visible ? 10 : 16; verticalCenter: parent.verticalCenter }
                        Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: row.o.name || row.o.address; font { family: Theme.ui; pixelSize: 15; weight: Font.DemiBold } color: Theme.fg }
                        Caption {
                            px: 10
                            // 只寫畫面上看不出來的：連線中、要登入、已存（Wi-Fi）、新裝置與電量（藍牙）。
                            // 已連線看實心圖示、訊號與加密看圖示的格數與鎖頭，所以不再寫 connected、82%、wpa3
                            visible: text !== ""
                            text: root.isWifi
                                ? (row.busy ? "connecting" : row.on && root.portal ? "sign in" : !row.on && row.o.known ? "saved" : "")
                                : [row.o.pairing ? "pairing" : row.o.state === BluetoothDeviceState.Connecting ? "connecting" : row.o.state === BluetoothDeviceState.Disconnecting ? "disconnecting" : !row.o.paired ? "new" : "",
                                   row.o.batteryAvailable ? `${Math.round(row.o.battery * 100)}%` : ""].filter(x => x).join(" · ")
                        }
                    }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        // 點在「忘記」鈕上時不要同時連線／中斷
                        onTapped: ep => {
                            if (root.confirm) return; // 確認忘記時，點列本身不做事
                            const q = row.mapToItem(fg, ep.position.x, ep.position.y);
                            if (fg.visible && q.x >= 0 && q.y >= 0 && q.x <= fg.width && q.y <= fg.height) return;
                            root.tap(row.o);
                        }
                    }
                    // 右鍵（已存的網路／已配對的裝置）：進到忘記確認
                    // 右鍵：同「⋯」，進到忘記確認
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: { root.touched(); if (row.forgettable) root.confirm = row.o; } }
                    // NM 要求密鑰（沒有密碼或密碼錯）：重新出現密碼欄
                    Connections {
                        target: root.isWifi ? row.o : null
                        ignoreUnknownSignals: true
                        function onConnectionFailed(r) {
                            if (r === ConnectionFailReason.NoSecrets) root.ask = row.o;
                            else root.err = ConnectionFailReason.toString(r);
                        }
                    }
                }
            }

            // 忘記確認：說明後果、取消在左、警示色的「Forget」在右
            Rectangle {
                visible: !!root.confirm
                width: list.width
                height: cfCol.height + 24
                radius: root.rowR
                color: Theme.s1
                border { width: 1; color: Theme.s3 }
                Column {
                    id: cfCol
                    x: 16
                    y: 12
                    width: parent.width - 32
                    spacing: 12
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: root.isWifi ? "忘記後，下次連線要重新輸入密碼。" : "忘記後，要重新配對才能連線。"
                        font { family: Theme.ui; pixelSize: 13 }
                        color: Theme.grey
                    }
                    Row {
                        anchors.right: parent.right
                        spacing: 8
                        Rectangle {
                            width: cTxt.width + 32; height: 36; radius: 18
                            color: Theme.s2
                            Text { id: cTxt; anchors.centerIn: parent; text: "Cancel"; font { family: Theme.ui; pixelSize: 13 } color: Theme.fg }
                            TapHandler { onTapped: { root.touched(); root.confirm = null; } }
                            StateLayer {}
                        }
                        Rectangle {
                            width: fTxt.width + 32; height: 36; radius: 18
                            color: Theme.red
                            Text { id: fTxt; anchors.centerIn: parent; text: "Forget"; font { family: Theme.ui; pixelSize: 13; weight: Font.Bold } color: Theme.c("on_error", "#690005") }
                            TapHandler { onTapped: { root.touched(); const o = root.confirm; root.confirm = null; o?.forget(); } }
                            StateLayer { tint: Theme.c("on_error", "#690005") }
                        }
                    }
                }
            }

            Rectangle {
                visible: !!root.ask
                width: list.width
                height: 56
                radius: root.rowR
                color: Theme.s1
                border { width: 1; color: Theme.s3 }
                onVisibleChanged: if (visible) pw.forceActiveFocus()
                TextInput {
                    id: pw
                    anchors { left: parent.left; leftMargin: 22; right: go.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    font { family: Theme.mono; pixelSize: 16; letterSpacing: 2 }
                    color: Theme.fg
                    selectionColor: Theme.fg
                    selectedTextColor: Theme.ink
                    clip: true
                    onAccepted: if (text) go.send()
                    Caption { visible: !pw.text; anchors.verticalCenter: parent.verticalCenter; text: "enter password"; color: Theme.mute }
                }
                Rectangle {
                    id: go
                    function send() { root.touched(); root.ask.connectWithPsk(pw.text); pw.text = ""; root.ask = null; }
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 44
                    height: 44
                    radius: root.iconR
                    color: pw.text ? Theme.fg : Theme.s3
                    Icon { anchors.centerIn: parent; text: "\u{F0054}"; font.pixelSize: 19; color: pw.text ? Theme.ink : Theme.grey }
                    TapHandler { onTapped: if (pw.text) go.send() }
                    StateLayer { visible: !!pw.text; tint: Theme.ink }
                }
            }

            Caption {
                visible: root.on && !root.ask && !root.rows.length
                x: 4
                topPadding: 4
                bottomPadding: 4
                text: root.isWifi ? "scanning…" : "nothing nearby"
            }
        }
    }
}
