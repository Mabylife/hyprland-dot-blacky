#!/bin/bash

# Get the first active player (not playerctld)
PLAYER=$(playerctl -l 2>/dev/null | grep -v playerctld | head -n1)

if [ -z "$PLAYER" ]; then
    echo ""
    exit 0
fi

# Get player status
STATUS=$(playerctl -p "$PLAYER" status 2>/dev/null)

if [ "$STATUS" = "Playing" ]; then
    ICON=" "
elif [ "$STATUS" = "Paused" ]; then
    ICON=" "
else
    echo ""
    exit 0
fi

# Get metadata
ARTIST=$(playerctl -p "$PLAYER" metadata artist 2>/dev/null)
TITLE=$(playerctl -p "$PLAYER" metadata title 2>/dev/null)

# Build output
if [ -n "$ARTIST" ] && [ -n "$TITLE" ]; then
    TEXT="$ARTIST - $TITLE"
elif [ -n "$TITLE" ]; then
    TEXT="$TITLE"
else
    TEXT="Unknown"
fi

# Escape special characters for markup
TEXT=$(echo "$TEXT" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')

# Truncate if too long
if [ ${#TEXT} -gt 50 ]; then
    TEXT="${TEXT:0:47}..."
fi

echo "$ICON $TEXT"
echo "$ICON $TEXT"
echo ""
