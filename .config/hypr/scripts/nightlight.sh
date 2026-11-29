#!/bin/sh
# 2026-11-30 夜燈（screen shader 版，取代 hyprsunset；原因見 ../shaders/nightlight.frag）
#   nightlight.sh [toggle]  Super+Alt+N、blacky 控制中心：切換（有通知）
#   nightlight.sh auto      Hyprland 啟動、nightlight.timer：依時段開或關
#   nightlight.sh on|off
# 狀態檔 $XDG_RUNTIME_DIR/nightlight-on：blacky 用它判斷開關，configs/extras.lua 重新載入設定時用它把 shader 補回來。
# 手動關掉後會維持到下一個時段切換點（timer 下次觸發）。
ON_AT=2000   # 20:00 起變暖
OFF_AT=0700  # 07:00 起恢復（改時間要一起改 systemd/user/nightlight.timer）

STATE="$XDG_RUNTIME_DIR/nightlight-on"
SHADER="$HOME/.config/hypr/shaders/nightlight.frag"

apply() { hyprctl eval "hl.config({ decoration = { screen_shader = '$1' } })" >/dev/null; }
on()    { touch "$STATE"; apply "$SHADER"; }
off()   { rm -f "$STATE"; apply ""; }

case "${1:-toggle}" in
    on)  on ;;
    off) off ;;
    auto)
        now=$(date +%H%M)
        if [ "$now" -ge "$ON_AT" ] || [ "$now" -lt "$OFF_AT" ]; then on; else off; fi ;;
    toggle)
        if [ -e "$STATE" ]; then
            off; notify-send -a 夜燈 -i weather-clear "夜燈" "已關閉"
        else
            on;  notify-send -a 夜燈 -i weather-clear-night "夜燈" "已開啟（下一個時段切換點前維持）"
        fi ;;
    *) echo "usage: $0 [toggle|auto|on|off]" >&2; exit 2 ;;
esac
