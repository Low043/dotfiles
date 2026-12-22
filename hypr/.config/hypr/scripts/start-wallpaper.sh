#!/bin/bash

SYSTEM_WALLPAPER_DIR="/usr/share/wallpapers"
ENTRY="${1:-}"

# Kill existing instances to prevent duplicates
killall mpvpaper 2>/dev/null || true

# Exit silently if disabled or empty
if [[ -z "$ENTRY" || "$ENTRY" == "none" || "$ENTRY" == "off" ]]; then
    exit 0
fi

# Resolve path: explicit path or filename inside /usr/share/wallpapers/
if [[ "$ENTRY" == "~/"* ]]; then
    WALLPAPER="${HOME}/${ENTRY#\~/}"
elif [[ "$ENTRY" == */* ]]; then
    WALLPAPER="$ENTRY"
else
    WALLPAPER="${SYSTEM_WALLPAPER_DIR}/${ENTRY}"
fi

# Do not start mpvpaper if the file does not exist
if [[ ! -f "$WALLPAPER" ]]; then
    exit 0
fi

# Apply wallpaper to all connected monitors
for monitor in $(hyprctl monitors | awk '/^Monitor / {print $2}'); do
    mpvpaper -p -o "hwdec=auto-safe loop-file=inf no-audio" "$monitor" "$WALLPAPER" &
done
