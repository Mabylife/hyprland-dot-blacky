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

region=$(slurp -f '%wx%h+%x+%y') || exit 0   # Esc 取消
kill $freeze 2>/dev/null; freeze=

if [[ $mode == edit ]]; then
  magick "$tmp" -crop "$region" +repage png:- | swappy -f -
else
  file="$HOME/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png"
  mkdir -p "${file:h}"
  magick "$tmp" -crop "$region" +repage "$file" && wl-copy < "$file"
fi
