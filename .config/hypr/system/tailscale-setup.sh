#!/usr/bin/env bash
# 2026-12-02 Tailscale：開機自動啟動，讓 mabylife 不用 sudo 就能 up/down
# 用法：sudo bash ~/.config/hypr/system/tailscale-setup.sh
# 原因：blacky 控制中心的 Tailscale 開關直接跑 `tailscale up/down`，沒有 operator 會被拒絕
set -e
systemctl enable --now tailscaled
tailscale set --operator=mabylife
echo "完成：tailscaled 已 enable，operator=mabylife"
