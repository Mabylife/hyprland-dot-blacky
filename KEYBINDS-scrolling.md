# Scrolling 佈局速查（2026-11-27）

概念（同 niri）：每個工作區是一條**往右無限延伸的視窗帶**，帶上是一欄一欄的視窗；**左右 = 在欄之間，上下 = 在欄內 / 換工作區**。新視窗開在目前欄的右邊，不會擠壓其他視窗。

## 鍵盤

| 鍵 | 動作 |
|---|---|
| Super + ← / → | 聚焦左 / 右一欄（頭尾循環，視窗帶跟著捲） |
| Super + ↑ / ↓ | 同一欄內上下聚焦 |
| Super + Ctrl + ← / → | 整欄跟左 / 右邊換位 |
| Super + Ctrl + ↑ / ↓ | 欄內上下移動視窗 |
| Super + Shift + ← / → | 欄寬 −5% / +5%（可按住） |
| Super + Shift + ↑ / ↓ | 欄內視窗高度調整（原本的） |
| Super + − / = | 欄寬在 1/3、1/2、2/3、全寬之間循環 |
| Super + M | 目前視窗暫時佔滿（再按一次還原） |
| Super + [ / ] | 把視窗推進左 / 右邊那欄；已經在多視窗欄裡就推出成獨立一欄 |
| Super + , | 併入左邊那欄（疊成上下） |
| Super + . | 拆出成自己一欄 |
| Super + X | 目前欄置中 |
| Super + Shift + X | 捲到讓目前欄完整入畫 |
| Super + O | 開關 overview |
| Super + Shift + T | scrolling ⇄ dwindle 臨時切換（reload / 換桌布後回到 scrolling） |
| Super + Tab | 上一個工作區（不變） |

## 滑鼠 / 觸控板

| 操作 | 動作 |
|---|---|
| 三指左右滑 | 捲動視窗帶 |
| 三指上下滑 | 切工作區（動畫改成上下） |
| 四指上滑 / 下滑 | 開 / 關 overview |
| Super + 滾輪 | 切工作區（不變） |
| Super + Shift + 滾輪 | 捲動視窗帶 |

## Overview 裡

點縮圖切工作區；方向鍵 / Tab 選、Enter 跳、Esc 取消。**scrolling 模式不支援拖曳視窗**，要搬視窗用 Super+Shift+數字。（2026-11-27 試過格狀模式：`config.json` 的 `overview.scrolling.enable` 改 false 就能拖曳，畫面外的欄也正常，但選擇維持直向 scrolling 模式）工作區直向排列，每條視窗帶整條縮放進縮圖（畫面外的欄也看得到）。

## 被移除 / 改變的舊 bind

- Super + P（pseudo）、Super + J（togglesplit）：dwindle 專用，移除
- Super + ← / →、Ctrl / Shift 版本：改成以「欄」為單位（切回 dwindle 時自動恢復原行為）
- 三指左右滑：原本切工作區，改成捲視窗帶；切工作區改三指上下

## 檔案

- `configs/layout-scrolling.lua`：佈局、快捷鍵、手勢、欄寬規則
- `configs/overview.lua`：overview 啟動、Super+O、四指手勢
- `~/.config/quickshell/overview/config.json`：overview 外觀（scale、透明度等，存檔即時生效）
- overview 模組本體：AUR `quickshell-overview-git`（/etc/xdg/quickshell/overview）。移除套件後記得 `sudo rm /etc/xdg/quickshell/overview/common/Appearance.colors.qml`（配色 symlink）
- 完全退回：`hyprland.lua` 刪掉最後兩個 require，或 `git -C ~/.config/hypr checkout f1450f8 -- .`
