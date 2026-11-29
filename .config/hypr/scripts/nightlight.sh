#!/bin/sh
# 2026-11-30 夜燈（screen shader 版，取代 hyprsunset；原因見 ../shaders/nightlight.frag）
#   nightlight.sh [toggle]  Super+Alt+N、blacky 控制中心：切換
#   nightlight.sh on|off
# 沒有排程、沒有通知：開了就一直開，關了就一直關（刻意拿掉原本 20:00／07:00 的 nightlight.timer）。
# 狀態檔放在 XDG_STATE_HOME 而不是 XDG_RUNTIME_DIR，重開機後維持原本的開關；
# blacky 用它判斷開關，configs/extras.lua 載入設定時用它把 shader 補回來。
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/nightlight-on"
SHADER="$HOME/.config/hypr/shaders/nightlight.frag"

apply() { hyprctl eval "hl.config({ decoration = { screen_shader = '$1' } })" >/dev/null; }
on()    { touch "$STATE"; apply "$SHADER"; }
off()   { rm -f "$STATE"; apply ""; }

case "${1:-toggle}" in
    on)  on ;;
    off) off ;;
    toggle) if [ -e "$STATE" ]; then off; else on; fi ;;
    *) echo "usage: $0 [toggle|on|off]" >&2; exit 2 ;;
esac
