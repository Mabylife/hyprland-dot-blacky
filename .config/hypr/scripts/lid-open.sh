#!/bin/sh
# 開蓋：還原 blacky 記住的筆電亮度（state.json 的 briLaptop，0…1），不是固定 100%。
# 合蓋時 subscriptions.lua 把背光設成 0；blacky 不記 0，所以這裡拿到的是合蓋前的亮度。沒記過（-1）或讀不到就 100%。
# 用原始值而不是百分比：取整到 % 會讓記住的值每開關一次就漂一點
dev=intel_backlight
f="${XDG_STATE_HOME:-$HOME/.local/state}/blacky/state.json"
max=$(cat /sys/class/backlight/$dev/max_brightness)
raw=$(jq -r --argjson m "$max" '(.briLaptop // -1) | if . > 0 then (. * $m | round) else $m end' "$f" 2>/dev/null)
brightnessctl -q -d $dev set "${raw:-$max}"
