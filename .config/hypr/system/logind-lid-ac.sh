#!/usr/bin/env bash
# 2026-12-01 插著電時合蓋不休眠
# 用法：sudo bash ~/.config/hypr/system/logind-lid-ac.sh
# 原因：KVM（PA249CGV 內建）切到 Windows 時 HDMI 會斷線，合蓋的筆電就不再算 docked，
# logind 照預設的 HandleLidSwitch=suspend 讓它休眠 → 切回來時這台在睡，沒有畫面。
# 沒插電（帶出門）時維持預設：合蓋就休眠。
set -e
mkdir -p /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/lid-ac.conf <<'EOF'
# 2026-12-01 插著電時合蓋不休眠（KVM 切到另一台時 HDMI 會斷線，合蓋的筆電不能睡）。
# 用電池時維持預設 HandleLidSwitch=suspend。閒置休眠在 ~/.config/hypr/hypridle.conf，同樣只在用電池時才休眠
[Login]
HandleLidSwitchExternalPower=ignore
EOF
# 讓 logind 重新讀設定（不要 restart：會把登入的 session 全部踢掉）
systemctl kill -s HUP systemd-logind
sleep 1
busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandleLidSwitchExternalPower
