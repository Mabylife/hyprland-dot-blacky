# blacky

Mabylife 的 Quickshell shell，取代原本桌面（BlackyArch）的 waybar 和 swaync。

- 版型來自 [glyph-rice](https://github.com/Nebelung-cloud/glyph-rice)（GPL-3.0，見 `LICENSE.glyph`）：左側直立 bar、右側控制中心、通知彈窗、螢幕邊緣 OSD
- 外觀照原本的 rice：配色跟 matugen（`colors.json` 由 `~/.config/matugen/templates/blacky-colors.json` 產生）、字型 JetBrainsMono Nerd Font、logo 是名字，點了開作品集
- 只畫畫面，不改任何系統設定（glyph 原本會改 Hyprland、kitty、gtk、螢幕、輸入）

啟動：`qs -c blacky`
指令：`qs -c blacky ipc call blacky toggleQuick`、`toggleBar`
Hyprland 快捷鍵：`hl.dsp.global("blacky:quick")`、`hl.dsp.global("blacky:bar")`
狀態（勿擾等）：`~/.local/state/blacky/state.json`

Hyprland 設定要加這條（否則 Hyprland 會給 blacky 的視窗加「從螢幕邊緣滑入」的動畫，bar、選單、控制中心的出現動畫都由 blacky 自己畫）：

```lua
hl.layer_rule({ match = { namespace = "blacky-.*" }, no_anim = true })
```
