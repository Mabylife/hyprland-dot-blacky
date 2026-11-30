pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// 通知：新的一則 → 上方小島＋頂端閃光；歷史 → 控制中心的通知卡片
Singleton {
    id: root

    readonly property var list: server.trackedNotifications.values
    property var times: ({}) // id → 收到的時間（Notification 本身沒有時間）
    signal arrived(var n)

    // 長時間工作的進度：通知帶 hint value（notify-send -h int:value:64 …）時，顯示在螢幕底部的進度條
    readonly property var task: list.slice().reverse().find(n => n.hints?.value !== undefined) ?? null

    NotificationServer {
        id: server
        actionsSupported: true
        imageSupported: true
        keepOnReload: false
        onNotification: n => {
            // 原本 ~/.config/hypr/scripts 的 volume.sh / brightness.sh 會送帶進度的通知當 OSD（給 swaync 用）。
            // blacky 在螢幕邊緣自己顯示音量、亮度，所以這兩種直接略過：不彈窗、不進通知列表
            const sync = n.hints?.["x-canonical-private-synchronous"] ?? "";
            if (sync === "volume_notif" || sync === "brightness_notif") { n.expire(); return; }
            n.tracked = true;
            root.times = Object.assign({}, root.times, { [n.id]: Date.now() });
            if (!Theme.state.dnd || root.urgent(n)) root.arrived(n);
        }
    }

    // DND 時只放行真正緊急的通知。瀏覽器的 Critical 不算：Chromium 在 GNOME／KDE 以外的 server 上，
    // 會把不自動消失的網頁通知（requireInteraction，Gmail、日曆等）一律標成 Critical，原本因此穿過 DND
    readonly property var browser: /chrom|zen|firefox|brave|vivaldi/i
    function urgent(n) {
        return n.urgency === NotificationUrgency.Critical
            && !browser.test(n.desktopEntry ?? "") && !browser.test(n.appName ?? "");
    }

    function clear() { for (const n of list.slice()) n.dismiss(); }
    function ago(n, now) {
        const m = Math.floor((now - (times[n.id] ?? now)) / 60000);
        return m < 1 ? "now" : m < 60 ? `${m} min` : `${Math.floor(m / 60)} h`;
    }

    // 未讀數寫進狀態（鎖定畫面等地方會用到）
    onListChanged: if (Theme.state.unread !== list.length) Theme.state.unread = list.length
}
