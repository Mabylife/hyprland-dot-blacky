#!/bin/zsh
# 區域截圖，預設凍結畫面。
#   screenshot.sh        存檔到 ~/Pictures/Screenshots 並複製到剪貼簿
#   screenshot.sh edit   送進 swappy 編輯
#
# 刻意先截整個螢幕、再讓使用者框範圍：slurp / hyprpicker 都是 overlay，一出現就會搶走滑鼠，
# hover 才會出現的選單（例如 blacky sidebar）會馬上關掉。先截圖就能把這種選單留在畫面裡。
# 注意：裁切直接用 slurp 的座標，假設螢幕 scale = 1（目前 eDP-1 是 1）。

mode=${1:-save}
tmp=$(mktemp --suffix=.png)
trap 'rm -f "$tmp"; [[ -n $freeze ]] && kill $freeze 2>/dev/null' EXIT

grim "$tmp" || exit 1

# 凍結畫面（只是視覺效果，實際輸出用的是上面那張）
hyprpicker -r -z &
freeze=$!
sleep 0.1

sel=$(slurp -f '%w %h %x %y') || exit 0   # Esc 取消
kill $freeze 2>/dev/null; freeze=
# slurp 給的是全域座標，grim 的整張圖則從「所有開著的螢幕」的左上角開始。
# 筆電停用、只剩外接（位置 1920x0）時兩者差 1920，不扣掉會裁到圖外面變成 1x1
read -r w h x y <<< "$sel"
read -r ox oy <<< "$(hyprctl monitors -j | jq -r '"\(min_by(.x).x) \(min_by(.y).y)"')"
region="${w}x${h}+$((x - ox))+$((y - oy))"

if [[ $mode == edit ]]; then
  magick "$tmp" -crop "$region" +repage png:- | swappy -f -
else
  file="$HOME/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png"
  mkdir -p "${file:h}"
  magick "$tmp" -crop "$region" +repage "$file" && wl-copy < "$file"
fi
