# blacky

Mabylife 的 Quickshell shell，取代原本桌面（BlackyArch）的 waybar 和 swaync。

- 版型來自 [glyph-rice](https://github.com/Nebelung-cloud/glyph-rice)（GPL-3.0，見 `LICENSE.glyph`）：左側直立 bar、右側控制中心、通知彈窗、螢幕邊緣 OSD
- 外觀照原本的 rice：配色跟 matugen（`colors.json` 由 `~/.config/matugen/templates/blacky-colors.json` 產生）、字型 JetBrainsMono Nerd Font、logo 是名字，點了開作品集
- 只畫畫面，不改任何系統設定（glyph 原本會改 Hyprland、kitty、gtk、螢幕、輸入）

啟動：`qs -c blacky`
指令：`qs -c blacky ipc call blacky toggleQuick`、`toggleBar`、`toggleWallpaper`、`togglePower`
Hyprland 快捷鍵：`hl.dsp.global("blacky:quick")`、`hl.dsp.global("blacky:bar")`、`hl.dsp.global("blacky:wallpaper")`、`hl.dsp.global("blacky:power")`
狀態（勿擾等）：`~/.local/state/blacky/state.json`

Hyprland 設定要加這條（否則 Hyprland 會給 blacky 的視窗加「從螢幕邊緣滑入」的動畫，bar、選單、控制中心的出現動畫都由 blacky 自己畫）：

```lua
hl.layer_rule({ match = { namespace = "blacky-.*" }, no_anim = true })
```

## 檔案對照

| 檔案 | 負責什麼 |
| --- | --- |
| `shell.qml` | 入口：每個螢幕一條 bar、控制中心、OSD；Hyprland 快捷鍵與 IPC |
| `Theme.qml` | 外觀：matugen 配色、字型、圓角與間距規則（同心圓角 `inner()`、彈出選單 `popPad`、控制中心方格網 `ccUnit`／`ccGap`）、會記住的狀態 |
| `Sys.qml` | 系統狀態：聲音、亮度、鍵盤配置、錄影、夜燈、飛航、咖啡因、藍牙重連 |
| `Notes.qml` | 通知服務（取代 swaync） |
| **bar/** | |
| `Bar.qml` | 左側 bar：名字、工作區、時鐘、tray、狀態圖示；懸浮選單的開關邏輯 |
| `TrayIcon.qml` | tray 的一個圖示（點擊、滾輪、滑過） |
| `TrayMenu.qml` | tray 的懸浮選單（app 的選單、子選單、勾選） |
| `StatusMenu.qml` | Wi-Fi／藍牙懸浮選單 |
| `AudioMenu.qml` | 音訊懸浮選單（輸出、輸入、各 app 音量） |
| `BatteryCard.qml` | 電池卡片（電量、狀態、電源模式） |
| `CalendarMenu.qml` | 月曆（點時鐘打開；左右鍵、滾輪換月，Esc 收起；週首跟系統 locale） |
| **quick/** | |
| `Quick.qml` | 控制中心（方格網排版：膠囊、圓形開關、滑桿、播放器、通知） |
| `Picker.qml` | Wi-Fi／藍牙清單（控制中心與 bar 選單共用；連線、密碼、配對、忘記） |
| `EdgeHover.qml` | 螢幕右緣的感應條，滑過去探出控制中心 |
| **osd/** | |
| `Osd.qml` | 通知小島、頂端閃光、右緣音量／亮度、底部進度 |
| `EdgeLight.qml` | 邊緣發光條 |
| **power/** | |
| `Power.qml` | 電源選單（Super+G，取代 wlogout）：鎖定、睡眠點一下；登出、重開、關機要長按。`BLACKY_POWER_DRYRUN=1` 只印指令不執行 |
| **wallpaper/** | 桌布抽屜（Super+W），取自 `~/Projects/custom_quickshells/wallpaper_picker`，改成從 bar 滑出的直向面板 |
| `Drawer.qml` | 抽屜視窗：位置、滑出動畫、鍵盤；內容打開才建立 |
| `Browser.qml` | 清單、搜尋、套用（matugen）、停用／復原、啟動進度（optimizing → colors → thumbs → outlines：幫 wallfx 去背新桌布 → loading） |
| `WallpaperCard.qml` · `SearchHud.qml` · `LoadingBar.qml` | 卡片（縮圖＋右側直排色票，選色就在色票上）、搜尋框、進度條 |
| `ColorCache.qml` · `ThumbCache.qml` · `SourceColor.qml` · `Search.qml` | 取色快取、縮圖快取、matugen 取色、檔名模糊搜尋 |
| **wallfx/** | 換桌布的轉場，移植自 [pocket-dots](https://github.com/diegoMalagrida/pocket-dots)（GPL-3.0）。matugen 的 `[config.wallpaper]` 呼叫 `set-wallpaper.sh`；blacky 沒開就退回 awww 淡入 |
| `WallpaperFx.qml` · `shaders/wallfx.frag` | 轉場本體：在 awww 上面蓋一層畫，中途讓 awww 瞬間換圖，畫完淡出。改 `.frag` 要換版本號重編 `.qsb`（指令在 QML 裡） |
| `wallfx.py` | 轉場用的圖：`contagio`（像素群落，只要 numpy）、`perfil`（人物描邊，birefnet-dynamic 去背，要先 `wallfx.py instalar`，venv＋模型約 2 GB；GPU 加速要 `intel-compute-runtime`）。快取在 `~/.cache/wallfx` |
| `set-wallpaper.sh` | 選轉場 → `qs -c blacky ipc call wallfx play …`。去背不在這裡做，在桌布抽屜的準備流程 |
| **services/** | |
| `Backlight.qml`、`Media.qml` | 螢幕亮度、目前的媒體播放器 |
| **components/**（共用元件） | |
| `Popout.qml` | bar 旁懸浮選單的視窗骨架（位置、滑出動畫、只讓卡片接收滑鼠） |
| `StateLayer.qml` | 滑過／按下的回饋層 |
| `Switch.qml` | 開關 |
| `MediaControls.qml` | 上一首／播放／下一首 |
| `Icon.qml`、`Caption.qml`、`Digits.qml` | Nerd Font 圖示、小標籤、大數字 |
| `BarStack.qml` | bar 直立時排成一欄、橫向時排成一列 |
| `WheelSteps.qml` | 滾輪一格一格的處理 |
| `Segments.qml` | 分段條 |
| `DesignScale.qml` | 以 1920×1080 設計稿像素為單位的畫布 |

新增檔案或 inline component 後，熱重載會認不得新型別（is not a type），按 `Super+R` 重啟一次就好。
