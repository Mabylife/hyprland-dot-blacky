# hyprland-dot-blacky

My Hyprland rice, built around **blacky**, my own Quickshell shell. Black & white: every color comes from matugen, but accents use the neutral roles (`on_surface`, `outline`, `surface_*`), so the wallpaper only tints it.

The previous version (waybar + swaync) lives in [hyprland-dot-b-w](https://github.com/Mabylife/hyprland-dot-b-w).

![showcase1](https://github.com/user-attachments/assets/24bdf44c-2c42-4f18-9d4d-bb4da4817387)
![showcase2](https://github.com/user-attachments/assets/4c55b962-a9a0-4905-8a2e-210a8e611095)


## What's in here

| Path | What |
|---|---|
| `.config/hypr` | Hyprland, config written in **Lua** (needs a Hyprland build with Lua config). Scrolling layout (niri-style), gestures, scratchpad, recording, screenshot editing, night light. `system/` holds the scripts that need sudo (overview, and logind: lid close doesn't suspend while on AC, so the laptop stays awake when the KVM is switched to another machine) |
| `.config/quickshell/blacky` | **blacky**: left vertical bar, tray, Wi-Fi / Bluetooth / audio popouts, calendar, control center, notifications, screen-edge OSD, wallpaper drawer with transitions (wallfx), power menu |
| `.config/quickshell/overview` | config for [quickshell-overview](https://aur.archlinux.org/packages/quickshell-overview-git) (Super+O) |
| `.config/matugen` | color templates: Hyprland, hyprlock, blacky, kitty, cava, GTK3 / GTK4, overview, vesktop |
| `.themes/Blacky` | GTK3 theme: WhiteSur-Dark-grey with matugen colors. Run `build.sh` once to extract WhiteSur's styles |
| `.config/kitty`, `cava`, `walker`, `yazi`, `swappy` | the rest of the desktop |
| `.config/systemd/user/elephant.service` | backend for the Walker launcher |
| `.config/electron-flags.conf`, `.config/chromium-flags.conf` | run Electron / Chromium apps on native Wayland (the electron wrapper and chromium read these flag files) |
| `.local/bin` | `gtk-reload` (re-read GTK colors without restarting apps), `bak` (central config backups), `figma` (Figma as a Chromium app window) |
| `.zprofile` | no display manager: tty1 login starts Hyprland |

Comments in the configs are in Traditional Chinese.

## Keys (the ones that differ from defaults)

| Key | Action |
|---|---|
| Super+D | Walker |
| Super+V | clipboard (Walker) |
| Super+S | blacky control center |
| Super+W | wallpaper drawer |
| Super+G | power menu: lock / sleep on click, log out / reboot / power off need a hold |
| Super+H / Super+R | hide the bar / restart blacky |
| Super+O | workspace overview |
| Super+L | hyprlock |

Scrolling layout keys are in [`.config/hypr/KEYBINDS-scrolling.md`](.config/hypr/KEYBINDS-scrolling.md).

## Install

The repo is the real copy: `install.sh` symlinks each path into `$HOME`, so editing a config edits the repo.

```bash
git clone https://github.com/Mabylife/hyprland-dot-blacky ~/Projects/hyprland-dot-blacky
cd ~/Projects/hyprland-dot-blacky
./install.sh --check   # see what would change
./install.sh           # anything in the way is moved to ~/.local/state/dotfiles-replaced/<date>/
systemctl --user enable --now elephant
bash ~/.themes/Blacky/build.sh
sudo bash ~/.config/hypr/system/qs-overview-aur-link.sh
sudo bash ~/.config/hypr/system/qs-overview-fullscreen.sh
sudo bash ~/.config/hypr/system/logind-lid-ac.sh
```

Main packages (Arch): `hyprland hyprlock hypridle hyprsunset quickshell-git quickshell-overview-git matugen awww walker elephant kitty cava yazi swappy gpu-screen-recorder grim slurp cliphist brightnessctl pamixer playerctl`, plus WhiteSur GTK / icon themes, Bibata cursor and Maple Mono NF.

Some paths are hard-coded to `/home/mabylife`; change them if you use these files.

## License

GPL-3.0. blacky started from [glyph-rice](https://github.com/Nebelung-cloud/glyph-rice) (GPL-3.0, see `.config/quickshell/blacky/LICENSE.glyph`).
