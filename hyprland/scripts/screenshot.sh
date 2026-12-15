#!/bin/sh
# Screenshot helper: whole screen (default) or region ($1 = region).
# Saved to ~/Pictures/Screenshots and copied to the clipboard.
dir="$HOME/Pictures/Screenshots"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"
if [ "$1" = region ]; then
    geom=$(slurp) || exit 0
    grim -g "$geom" "$file" || exit 1
else
    grim "$file" || exit 1
fi
wl-copy --type image/png < "$file"
notify-send -a screenshot -i "$file" "Screenshot" "$(basename "$file")"
