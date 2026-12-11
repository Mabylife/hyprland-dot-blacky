#!/usr/bin/env bash
# Link this repo into $HOME. The repo is the real copy: every path in LINKS becomes a symlink into it,
# so editing a config edits the repo.
#
#   ./install.sh            create the links
#   ./install.sh --check    only report what would change
#
# Anything already at a target that isn't the right link is moved to
# ~/.local/state/dotfiles-replaced/<date>/<path> first (nothing is deleted).
set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
STASH="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-replaced/$(date +%F)"
CHECK=0
[ "${1:-}" = --check ] && CHECK=1

# Paths relative to $HOME. Whole directories where the app keeps nothing else there,
# single files where the directory is shared with other programs.
LINKS=(
	.config/hypr
	.config/quickshell/blacky
	.config/quickshell/overview
	.config/matugen
	.config/kitty
	.config/cava
	.config/walker
	.config/yazi
	.config/swappy
	.config/gtk-3.0/settings.ini
	.config/gtk-4.0/settings.ini
	.config/systemd/user/elephant.service
	.config/electron-flags.conf
	.config/chromium-flags.conf
	.themes/Blacky
	.local/bin/bak
	.local/bin/gtk-reload
	.local/bin/figma
	.local/share/monkeytype-blacky
	.zprofile
)

for rel in "${LINKS[@]}"; do
	src="$REPO/$rel" dst="$HOME/$rel"
	[ -e "$src" ] || [ -L "$src" ] || { echo "missing in repo: $rel" >&2; exit 1; }
	if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
		echo "ok      $rel"; continue
	fi
	if [ $CHECK = 1 ]; then
		if [ -e "$dst" ] || [ -L "$dst" ]; then echo "replace $rel"; else echo "link    $rel"; fi
		continue
	fi
	if [ -e "$dst" ] || [ -L "$dst" ]; then
		to="$STASH/$rel"
		[ -e "$to" ] || [ -L "$to" ] && to="$to.$(date +%s)" # same day, second run: don't nest into the first one
		mkdir -p "$(dirname "$to")"
		mv "$dst" "$to"
		echo "moved   $rel -> $to"
	fi
	mkdir -p "$(dirname "$dst")"
	ln -s "$src" "$dst"
	echo "linked  $rel"
done
