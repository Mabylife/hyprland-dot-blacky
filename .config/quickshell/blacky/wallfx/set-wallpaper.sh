#!/usr/bin/env bash
# set-wallpaper.sh <image> — matugen 的 [config.wallpaper] 指令（~/.config/matugen/config.toml）。
#
# 取代原本的 `awww img --transition-type center ...`：轉場改由 blacky 的 WallpaperFx.qml 畫
# （移植自 pocket-dots），awww 只負責在轉場中間瞬間換掉底下那張。
# 任何一環不在（blacky 沒開、awww 現在不是圖片、wallfx 出錯），就退回 awww 自己的淡入，
# 桌布一定要換得掉。
#
# 轉場種類由 wallfx.py elige 決定：有做好人物去背的桌布 → perfil（描輪廓），其他 → contagio。
# 去背要先 `wallfx.py instalar`（約 1 GB），沒裝就全部是 contagio；去背本身在桌布抽屜的準備流程裡做。
set -uo pipefail

IMG="${1:-}"
[ -f "$IMG" ] || { echo "set-wallpaper.sh: 找不到 $IMG" >&2; exit 1; }
IMG="$(realpath -- "$IMG")"
HERE="$(dirname "$(realpath -- "$0")")"
WALLFX="$HERE/wallfx.py"

# 同時兩次換桌布會互相踩（第二次的 awww 換在第一次的轉場中間），排隊一個一個來
if exec 9>"${XDG_RUNTIME_DIR:-/tmp}/blacky-set-wallpaper.lock" 2>/dev/null; then
    flock 9
fi

OLD_IMG="$(awww query 2>/dev/null | sed -n 's/.*currently displaying: image: //p' | head -n1)"
ok=""
if [ -n "$OLD_IMG" ] && [ -f "$OLD_IMG" ] && [ "$OLD_IMG" != "$IMG" ]; then
    eleccion="$(python3 "$WALLFX" elige "$IMG" 2>/dev/null 9>&-)"
    if [ -n "$eleccion" ]; then
        read -r kind map line <<<"$eleccion"
        [ "$(qs -c blacky ipc call wallfx play "$OLD_IMG" "$IMG" "$kind" "$map" "${line:-$map}" 2>/dev/null)" = ok ] && ok=1
    fi
fi
[ -n "$ok" ] || awww img "$IMG" --transition-type fade --transition-duration 0.5 >/dev/null 2>&1 \
    || awww img "$IMG" >/dev/null 2>&1 || true

# 去背不在這裡做：桌布抽屜打開時的準備流程（outlines 階段）會幫新桌布做好
exit 0
