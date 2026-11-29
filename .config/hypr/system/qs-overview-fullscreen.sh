#!/usr/bin/env bash
# 2026-11-28 讓 quickshell-overview 的背景（模糊／backdrop）蓋滿整個螢幕，包含 blacky bar 底下
# 用法：sudo bash ~/.config/hypr/system/qs-overview-fullscreen.sh
#
# 為什麼：blacky bar 在左邊保留了 78px 的 exclusive zone。overview 的全螢幕 PanelWindow
# 沒設 exclusionMode，預設 Normal 會被 Hyprland 排在保留區之後（xywh 78 0 1842 1080），
# 所以模糊只到 bar 右邊。跟 z-index／layer 無關。改成 ExclusionMode.Ignore 才會是 0 0 1920 1080。
#
# 檔案屬於 AUR 套件 quickshell-overview-git，paru 更新會覆蓋，
# 所以同時裝一個 pacman hook，每次裝／更新這個套件後自動重新補上。
# 還原：sudo rm /etc/pacman.d/hooks/qs-overview-fullscreen.hook /usr/local/bin/qs-overview-fullscreen-patch
#       再 paru -S quickshell-overview-git 拿回原檔
set -euo pipefail

PATCHER=/usr/local/bin/qs-overview-fullscreen-patch
HOOK=/etc/pacman.d/hooks/qs-overview-fullscreen.hook

install -Dm755 /dev/stdin "$PATCHER" <<'EOF'
#!/bin/sh
# 由 ~/.config/hypr/system/qs-overview-fullscreen.sh 安裝；pacman hook qs-overview-fullscreen.hook 呼叫
# 在 overview 的 PanelWindow 補 exclusionMode: ExclusionMode.Ignore，讓背景蓋過 bar 的 exclusive zone
f=/etc/xdg/quickshell/overview/modules/overview/Overview.qml
[ -f "$f" ] || exit 0
grep -q "exclusionMode" "$f" && exit 0
if ! grep -q "WlrLayershell.layer: WlrLayer.Overlay" "$f"; then
	echo "qs-overview-fullscreen-patch: 找不到錨點行，上游檔案可能改了，沒有補上" >&2
	exit 1
fi
sed -i 's|^\( *\)WlrLayershell.layer: WlrLayer.Overlay.*$|&\n\1exclusionMode: ExclusionMode.Ignore // 本機補丁（qs-overview-fullscreen.hook）：蓋過 bar 的 exclusive zone|' "$f"
EOF

install -Dm644 /dev/stdin "$HOOK" <<EOF
# 由 ~/.config/hypr/system/qs-overview-fullscreen.sh 建立：overview 背景蓋過 blacky bar 的 exclusive zone
[Trigger]
Operation = Install
Operation = Upgrade
Type = Package
Target = quickshell-overview-git

[Action]
Description = Patching quickshell-overview to ignore exclusive zones...
When = PostTransaction
Exec = $PATCHER
EOF

"$PATCHER"
grep -n "exclusionMode" /etc/xdg/quickshell/overview/modules/overview/Overview.qml
echo "完成。重啟 overview：pkill -f 'qs -c overview'; qs -c overview & disown"
