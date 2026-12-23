# 沒有 display manager：tty1 登入後直接啟動 Hyprland
if [ -z "$WAYLAND_DISPLAY" ] && [ "$(tty)" = "/dev/tty1" ]; then
    exec start-hyprland
fi


# Added by Antigravity CLI installer
export PATH="/home/mabylife/.local/bin:$PATH"
