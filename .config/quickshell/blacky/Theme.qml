pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// blacky 的外觀：顏色全部來自 matugen（桌布換了，colors.json 被 matugen 重寫，這裡自動跟著變），
// 字型全部是 JetBrainsMono Nerd Font（和 waybar、kitty 一樣）。
// 介面沿用 glyph 的 Theme（s1/s2/s3、fg/ink/grey…），所以從 glyph 帶來的元件不用改名字就能用。
// 和 glyph 不同：這裡只負責「畫面」，不改 Hyprland、kitty、gtk、螢幕、輸入等任何系統設定。
Singleton {
    id: root

    // ---- matugen 顏色 ----
    FileView {
        id: colorsFile
        path: Quickshell.shellPath("colors.json")
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var m: {
        try { return JSON.parse(colorsFile.text()); } catch (e) { return ({}); }
    }
    function c(name, fallback) { return m[name] ?? fallback; }

    readonly property bool light: false
    // 文字與圖示
    readonly property color fg: c("on_surface", "#e9e2d4")         // 主要文字、亮起的東西（像 waybar 目前工作區的底色）
    readonly property color ink: c("surface", "#16130b")           // 亮底上的字（fg 當背景時的文字色）
    readonly property color grey: c("on_surface_variant", "#cec6b4") // 次要文字
    readonly property color mute: c("outline", "#979080")          // 停用、不可按
    // 表面：panel 底 → 卡片 → 按鈕/滑過
    readonly property color s1: c("surface_container_lowest", "#110e07") // 不透明，同 glyph（半透明在 layer 上看起來比數值透很多，選單後面的字會透出來）
    readonly property color s2: c("surface_container_high", "#2e2a21")
    readonly property color s3: c("surface_container_highest", "#39352b")
    readonly property color accent: c("primary", "#e1c46d")
    // 次要按鈕（Caelestia 選單的「Back」用的 secondary container）
    readonly property color sec: c("secondary_container", "#4f4632")
    readonly property color onSec: c("on_secondary_container", "#f1e1c2")
    readonly property color red: c("error", "#ffb4ab")
    readonly property color glow: c("primary", "#e1c46d")
    // accent 當背景時上面的字色（matugen 的 on_primary）
    // 顏色漸變的「透明」：同一個顏色、透明度 0。不要用 "transparent"（= 透明的黑色 #00000000），
    // 它和別的顏色之間做 ColorAnimation 時，中間幾格會是半透明的深色，看起來像閃一下黑
    function clear(col) { return Qt.alpha(col, 0); }
    function on(col) { return Qt.colorEqual(col, accent) ? c("on_primary", "#3d2f00") : ink; }

    // ---- 字型：自 build 的 Maple Mono NFM TC（含 Nerd Font 圖示與繁中），和 kitty / VS Code 一致 ----
    readonly property string ui: "Maple Mono NFM TC"
    readonly property string mono: "Maple Mono NFM TC"
    readonly property string dot: "Maple Mono NFM TC"
    readonly property string nf: "Maple Mono NFM TC"

    // ---- 尺寸與動畫 ----
    readonly property real s: 1                       // 版面以 1920×1080 設計，這台就是 1x
    function corner(r) { return r; }
    // 同心圓角：貼在容器角落的元件，圓角 = 容器圓角 − 內距（反過來：容器 = 角落元件 + 內距）
    function inner(outer, pad) { return Math.max(0, outer - pad); }
    // bar 在左邊時的寬度（也是它保留的 exclusive zone）；蓋住整個螢幕的選單用它讓開 bar
    readonly property real barW: Math.ceil(78 * s)
    readonly property real panelR: 48   // 控制中心面板
    readonly property real panelPad: 24
    // 控制中心的方格網（參考 iOS 18 控制中心、Nothing OS 快速設定）：所有尺寸從「一格」與「間距」推出。
    // 圓形開關＝一格；Wi-Fi／藍牙膠囊跨兩格、和圓形同高；播放器高一格；滑桿高約 2/3 格。
    // 面板寬度＝四格＋三個間距＋兩側內距。改這兩個值，整個面板等比例縮放
    readonly property real ccUnit: 80
    // 間距約一格的 1/5（iOS 控制中心的模組間距大約是模組的 1/5–1/4；Material 3 大元件間常用 16）
    readonly property real ccGap: 16
    readonly property real ccWidth: 4 * ccUnit + 3 * ccGap        // 內容寬 368
    readonly property real ccPanelWidth: ccWidth + 2 * panelPad   // 面板寬 416
    // 間距（參考 Material 3／iOS 彈出面板）：彈出選單四邊 20；最上面是文字標題時上方再多 4，
    // 因為文字比圖示、按鈕輕，同樣距離看起來比較擠
    readonly property real popPad: 20
    readonly property real textTop: 4
    readonly property real cardR: inner(panelR, panelPad) // 面板裡的卡片（通知、播放器）＝ 26
    readonly property int t: 280
    readonly property var glide: [0.25, 1, 0.5, 1, 1, 1] // ease-out-quart
    // 12 小時制，和 waybar 的時鐘一樣
    function hh(d) { return Qt.formatTime(d, "h"); }
    function scr(name, key) { return true; }

    // ---- 會記住的狀態（勿擾等），存在 ~/.local/state/blacky/state.json ----
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/blacky"
    FileView {
        path: root.stateDir + "/state.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: st
            property bool dnd: false
            property bool edges: true                       // 螢幕邊緣的音量／亮度／進度條
            property string barAt: "left"
            property var bar: ["wifi", "bluetooth", "sound", "notes", "battery"]
            property bool barTitle: false
            property bool quickHover: true                  // 滑到右邊緣會探出控制中心
            property int briSteps: 20
            // 記住的亮度（0…1，-1＝還沒記過）。筆電：合蓋的 0 和 hypridle 調暗的值不記，開蓋時由
            // hypr/scripts/lid-open.sh 讀這裡還原（不是固定 100%）；外接：DDC 恢復顯示時還原，
            // 每台螢幕各記各的（key 是 ddcutil 的型號：宿舍 PA249CGV、家裡 XG32VC 不會互相套用）
            property real briLaptop: -1
            property var briMonitors: ({})
            property int unread: 0
            property bool trayTint: true                    // tray 圖示染成單色（false：保留 app 原本的顏色）
            // 不顯示在 tray 的 app（id 或標題含這些字，不分大小寫）。nm-applet、blueman-applet 照常在背景當密碼／配對代理，
            // 但功能和 bar 的 Wi-Fi、藍牙圖示重複，所以只藏圖示
            property var trayHidden: ["nm-applet", "nm_applet", "blueman"]
        }
    }
    readonly property alias state: st
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", stateDir])
}
