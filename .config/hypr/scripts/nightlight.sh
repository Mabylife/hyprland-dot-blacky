#!/bin/sh
# 2026-11-27 夜燈開關（從 rice 挑回來的功能，見 configs/extras.lua）
# hyprsunset 在跑 → 關掉（螢幕回正常色）；沒在跑 → 啟動（依 hyprsunset.conf 的排程）
# 2026-11-30 改成 systemctl：service 設了 Restart=always，用 pkill 關會被立刻重啟，stop 才不會
if systemctl --user is-active -q hyprsunset.service; then
    systemctl --user stop hyprsunset.service
    notify-send -a 夜燈 -i weather-clear "夜燈" "已關閉"
else
    systemctl --user start hyprsunset.service
    notify-send -a 夜燈 -i weather-clear-night "夜燈" "已開啟（20:00–07:00 自動變暖）"
fi
