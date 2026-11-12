#!/bin/zsh

killall -9 swaync
killall -9 waybar

# via systemd, so D-Bus activation doesn't start a second copy
systemctl --user restart swaync.service
waybar &
