#!/usr/bin/env bash
# Pick an entry from cliphist history with Walker and put it back on the clipboard.
# clip-bridge -c hands the data to the running clip-bridge daemon (no stray wl-copy process).
sel=$(cliphist list | walker --dmenu -p "剪貼簿歷史") || exit 0
[ -n "$sel" ] || exit 0
printf '%s' "$sel" | cliphist decode | clip-bridge -c
