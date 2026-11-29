-- monitors
require("configs.monitors")

-- subscriptions
require("configs.subscriptions")

-- misc
require("configs.misc")

-- windows rules / layer rules
require("configs.windowrules")

-- look and feel
require("configs.looknfeel")

-- user animations
require("configs.userAnimation")

-- input
require("configs.input")

-- keybinds
require("configs.keybinds")

-- 2026-11-27 從試用的 rice 挑回來的功能（手勢、錄影、截圖編輯、scratchpad、夜燈）
require("configs.extras")

-- 2026-11-27 滾動佈局（niri 式）與 workspace overview；拿掉這兩行就回到 dwindle、沒有 overview
require("configs.layout-scrolling")
require("configs.overview")

-- 2026-11-27 blacky 取代 waybar / swaync（bar、通知、控制中心）；舊的 waybar / swaync 版本存在 github.com/Mabylife/hyprland-dot-b-w
require("configs.blacky")
