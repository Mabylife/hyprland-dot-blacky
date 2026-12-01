//@ pragma IconTheme WhiteSur-grey-dark
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "bar"
import "osd"
import "power"
import "quick"
import "wallpaper"
import "wallfx"

// blacky：Mabylife 的 shell。取代 waybar（bar）和 swaync（通知、控制中心）。
// 版型來自 glyph-rice（GPL-3.0，見 LICENSE.glyph），配色跟 matugen、字型是 JetBrainsMono，和原本的 rice 一致。
// 啟動：qs -c blacky
// 快捷鍵（Hyprland）：hl.dsp.global("blacky:quick") 開關控制中心、"blacky:bar" 顯示／隱藏 bar、"blacky:wallpaper" 桌布抽屜、"blacky:power" 電源選單
// 指令：qs -c blacky ipc call blacky toggleQuick / toggleBar / toggleWallpaper / togglePower
ShellRoot {
    id: shell

    property bool barShown: true
    // quickshell-overview（Super+O）開著時，bar 要在它的模糊背景之上：見 Bar.qml 的 overlay
    property bool overviewUp: false

    Connections {
        target: Hyprland
        // 用 Hyprland 的 openlayer 事件而不是自己猜：事件到的時候 overview 一定已經出現，副本才會疊在它上面
        // namespace 是 quickshell:overview-blur（enableBlur）或 quickshell:overview
        function onRawEvent(event) {
            if (event.name !== "openlayer" && event.name !== "closelayer") return;
            if (!event.data.startsWith("quickshell:overview")) return;
            shell.overviewUp = event.name === "openlayer";
        }
    }

    Quick {
        id: quick
        onPowerRequested: power.show()
        // 連到需要登入頁的 Wi-Fi：打開瀏覽器讓它跳轉
        onPortalRequested: Quickshell.execDetached(["xdg-open", "http://neverssl.com"])
    }
    Osd {}
    Drawer { id: wallpaper }
    Power { id: power }
    WallpaperFx {} // 換桌布的轉場（wallfx/，由 matugen 呼叫 wallfx/set-wallpaper.sh）

    Variants {
        model: Quickshell.screens
        Scope {
            id: s
            required property var modelData
            EdgeHover { screen: s.modelData; onTriggered: quick.peek() }
            Bar {
                screen: s.modelData
                visible: shell.barShown
                onTrayClicked: quick.toggle()
            }
            Bar {
                screen: s.modelData
                overlay: true
                visible: shell.barShown && shell.overviewUp
            }
        }
    }

    GlobalShortcut { appid: "blacky"; name: "quick"; description: "控制中心"; onPressed: quick.toggle() }
    GlobalShortcut { appid: "blacky"; name: "wallpaper"; description: "桌布抽屜"; onPressed: wallpaper.toggle() }
    GlobalShortcut { appid: "blacky"; name: "power"; description: "電源選單"; onPressed: power.toggle() }
    GlobalShortcut { appid: "blacky"; name: "bar"; description: "顯示／隱藏 bar"; onPressed: shell.barShown = !shell.barShown }

    IpcHandler {
        target: "blacky"
        function toggleQuick(): void { quick.toggle(); }
        function toggleBar(): void { shell.barShown = !shell.barShown; }
        function toggleWallpaper(): void { wallpaper.toggle(); }
        function togglePower(): void { power.toggle(); }
        function toggleCaffeine(): bool { Sys.caffeine = !Sys.caffeine; return Sys.caffeine; }
    }
}
