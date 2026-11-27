//@ pragma IconTheme Papirus-Dark
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "bar"
import "osd"
import "quick"
import "wallpaper"
import "wallfx"

// blacky：Mabylife 的 shell。取代 waybar（bar）和 swaync（通知、控制中心）。
// 版型來自 glyph-rice（GPL-3.0，見 LICENSE.glyph），配色跟 matugen、字型是 JetBrainsMono，和原本的 rice 一致。
// 啟動：qs -c blacky
// 快捷鍵（Hyprland）：hl.dsp.global("blacky:quick") 開關控制中心、"blacky:bar" 顯示／隱藏 bar、"blacky:wallpaper" 桌布抽屜
// 指令：qs -c blacky ipc call blacky toggleQuick / toggleBar / toggleWallpaper
ShellRoot {
    id: shell

    property bool barShown: true

    Quick {
        id: quick
        onPowerRequested: Quickshell.execDetached(["wlogout"])
        // 連到需要登入頁的 Wi-Fi：打開瀏覽器讓它跳轉
        onPortalRequested: Quickshell.execDetached(["xdg-open", "http://neverssl.com"])
    }
    Osd {}
    Drawer { id: wallpaper }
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
        }
    }

    GlobalShortcut { appid: "blacky"; name: "quick"; description: "控制中心"; onPressed: quick.toggle() }
    GlobalShortcut { appid: "blacky"; name: "wallpaper"; description: "桌布抽屜"; onPressed: wallpaper.toggle() }
    GlobalShortcut { appid: "blacky"; name: "bar"; description: "顯示／隱藏 bar"; onPressed: shell.barShown = !shell.barShown }

    IpcHandler {
        target: "blacky"
        function toggleQuick(): void { quick.toggle(); }
        function toggleBar(): void { shell.barShown = !shell.barShown; }
        function toggleWallpaper(): void { wallpaper.toggle(); }
    }
}
