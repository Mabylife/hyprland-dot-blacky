#!/bin/sh
# 2026-11-27 錄影（從 rice 挑回來的功能，見 configs/extras.lua）
#   record.sh screen [sound]   錄目前的螢幕，sound 會一起錄系統聲音
#   record.sh region           框選範圍錄影
# 正在錄的時候執行任何一種 → 停止並存檔
dir="$HOME/Videos/Recordings"
if pkill -INT -f '^gpu-screen-recorder'; then
    notify-send -a 錄影 -i media-record "錄影" "已存到 $dir"
    exit 0
fi
mkdir -p "$dir"
out="$dir/rec-$(date +%Y%m%d-%H%M%S).mp4"
case "$1" in
    region)
        r=$(slurp -f '%wx%h+%x+%y') || exit 0   # Esc 取消框選就不錄
        set -- -w region -region "$r" ;;
    *)
        mon=$(hyprctl activeworkspace -j | jq -r .monitor)
        [ "$2" = sound ] && set -- -w "$mon" -a default_output || set -- -w "$mon" ;;
esac
notify-send -a 錄影 -i media-record "錄影中" "同一組鍵再按一次停止"
exec gpu-screen-recorder "$@" -f 60 -o "$out"
