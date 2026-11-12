#!/bin/zsh
mkdir -p "$HOME/Pictures/Screenshots"

# Copy to clipboard
file="$HOME/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png"
mkdir -p "${file:h}"
grim -g "$(slurp)" - | tee "$file" | wl-copy
