#!/usr/bin/env bash
# 把 WhiteSur-Dark-grey 的 GTK3 樣式從 gtk.gresource 解成一般檔案，放進 Blacky（2026-11-29）
#
# 為什麼不直接 symlink gtk.gresource：主題目錄裡有 gtk.gresource 時，GTK3 會直接載入 gresource 裡的
# gtk.css，跳過目錄裡的 gtk.css，所以 blacky-colors.css 永遠不會被讀到（實測）。
# WhiteSur 的 CSS 用相對路徑引用圖檔（assets/、windows-assets/），保持同樣的結構解出來就能用。
#
# WhiteSur 更新（重裝）後重跑一次：bash ~/.themes/Blacky/build.sh
set -euo pipefail
src=~/.themes/WhiteSur-Dark-grey/gtk-3.0/gtk.gresource
dst=~/.themes/Blacky/gtk-3.0
prefix=/org/gnome/theme/

rm -rf "$dst/assets" "$dst/windows-assets" "$dst/gtk.gresource"
gresource list "$src" | while read -r res; do
    rel=${res#"$prefix"}
    case $rel in
        gtk.css) rel=whitesur.css ;;          # 名字讓給 Blacky 自己的 gtk.css
        gtk-dark.css) rel=whitesur-dark.css ;;
    esac
    mkdir -p "$dst/$(dirname "$rel")"
    gresource extract "$src" "$res" > "$dst/$rel"
done

# 兩個都用深色版：這套桌面只用深色，app 沒要求 dark variant 時也要是深色
for v in gtk gtk-dark; do
    cat > "$dst/$v.css" <<EOF
/*
 * Blacky：外觀全部是 WhiteSur-Dark-grey（whitesur-dark.css，由 build.sh 從它的 gresource 解出來），
 * 只蓋掉底色，顏色在 blacky-colors.css（matugen 產生）。
 * 為什麼要自己的主題：GTK3 app 和 Zen（Gecko 從 GTK3 主題讀系統顏色）在主題名改變時會重讀主題檔，
 * 但不會重讀 ~/.config/gtk-3.0/gtk.css。換色後 gtk-reload theme 切一下主題名，就能不重開 app 換色。
 */
@import url("whitesur-dark.css");
@import url("blacky-colors.css");
EOF
done
echo "done: $(find "$dst" -type f | wc -l) files"
