#!/usr/bin/env bash

set -u

# 依照 pactl 目前可用的 sinks 自動循環切換
mapfile -t sinks < <(pactl list short sinks | awk '{print $2}')

if (( ${#sinks[@]} == 0 )); then
    if command -v notify-send >/dev/null; then
        notify-send -e "Audio Switch" "No audio output found"
    fi
    exit 1
fi

current_default_sink=$(pactl info | awk -F': ' '/Default Sink/{print $2}')
next_index=0

for index in "${!sinks[@]}"; do
    if [[ "${sinks[$index]}" == "$current_default_sink" ]]; then
        next_index=$(( (index + 1) % ${#sinks[@]} ))
        break
    fi
done

new_sink="${sinks[$next_index]}"

# 取得這個 sink 的顯示名稱
sink_description=$(pactl list sinks | awk -v target="$new_sink" '
    $1 == "Name:" { found = ($2 == target) }
    found && $1 == "Description:" {
        sub(/^[^:]*:[[:space:]]*/, "")
        print
        exit
    }
')

sink_description=${sink_description:-$new_sink}

# 切換預設輸出
pactl set-default-sink "$new_sink"

# 把正在播放的音訊移到新 sink
while read -r input_id; do
    [[ -n "$input_id" ]] && pactl move-sink-input "$input_id" "$new_sink"
done < <(pactl list short sink-inputs | awk '{print $1}')

# 若 CAVA 設定檔存在，就把監聽來源更新到新的 sink monitor
cava_cfg="$HOME/.config/cava/config"
if [[ -f "$cava_cfg" ]]; then
    monitor_source="${new_sink}.monitor"
    if grep -qi '^source' "$cava_cfg"; then
        sed -i "s|^source *=.*|source = $monitor_source|I" "$cava_cfg"
    else
        printf '\nsource = %s\n' "$monitor_source" >> "$cava_cfg"
    fi
fi

printf '[Audio Switch] %s\n' "$sink_description"

if command -v notify-send >/dev/null; then
    notify-send -e "Audio Output" "$sink_description"
fi
