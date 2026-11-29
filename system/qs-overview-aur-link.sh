#!/usr/bin/env bash
# 2026-11-27 quickshell-overview 改用 AUR 套件後，讓 matugen 配色接得上
# 用法：sudo bash ~/.config/hypr/system/qs-overview-aur-link.sh（先 paru -S quickshell-overview-git）
#
# 為什麼要這個：模組固定讀「自己資料夾」裡的 common/Appearance.colors.qml，
# AUR 版裝在 root 擁有的 /etc/xdg，matugen 換桌布時寫不進去。
# 所以在那裡放一個 symlink，指向使用者可寫的 ~/.config/quickshell/overview/Appearance.colors.qml。
# 這個 symlink 不屬於套件，pacman 更新套件時不會動它；移除套件後要手動刪（腳本最後會印出指令）。
set -euo pipefail

MODULE=/etc/xdg/quickshell/overview
LINK=$MODULE/common/Appearance.colors.qml
TARGET=/home/mabylife/.config/quickshell/overview/Appearance.colors.qml

if [ ! -f "$MODULE/shell.qml" ]; then
	echo "找不到 $MODULE/shell.qml，請先 paru -S quickshell-overview-git" >&2
	exit 1
fi

if [ -e "$LINK" ] && [ ! -L "$LINK" ]; then
	echo "$LINK 已存在且不是 symlink，停止（不覆蓋套件檔案）" >&2
	exit 1
fi

ln -sfn "$TARGET" "$LINK"
ls -l "$LINK"
echo "完成。移除套件後清理：sudo rm $LINK"
