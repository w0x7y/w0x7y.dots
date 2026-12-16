#!/bin/sh
# Switch the desktop between rime (dark) and rime frost (light).
#   theme.sh               toggle (the "Frost/Dark" pill in the control center)
#   theme.sh dark | light  set one (rime | rime-frost work too)
#   theme.sh apply         re-apply the saved variant
cfg="$HOME/.config"
state="$HOME/.local/state/rime"
mkdir -p "$state"
cur=$(cat "$state/variant" 2>/dev/null)
[ "$cur" = rime-frost ] || cur=rime

case "${1:-toggle}" in
    toggle) if [ "$cur" = rime ]; then v=rime-frost; else v=rime; fi ;;
    dark | rime) v=rime ;;
    light | frost | rime-frost) v=rime-frost ;;
    apply) v=$cur ;;
    *) echo "usage: theme.sh [toggle | dark | light | apply]" >&2; exit 2 ;;
esac
printf '%s\n' "$v" > "$state/variant"
if [ -w /var/cache/rime-greeter ]; then
    printf '%s\n' "$v" > /var/cache/rime-greeter/variant.tmp 2>/dev/null \
        && chmod 644 /var/cache/rime-greeter/variant.tmp \
        && mv -f /var/cache/rime-greeter/variant.tmp /var/cache/rime-greeter/variant
fi

if [ "$v" = rime-frost ]; then
    scheme=prefer-light gtk=Rime-Frost prefer_dark=0 tone=light icons=Papirus-Light
else
    scheme=prefer-dark gtk=Rime prefer_dark=1 tone=dark icons=Papirus-Dark
fi
if [ ! -d /usr/share/icons/Papirus ] && [ ! -d "$HOME/.local/share/icons/Papirus" ]; then
    icons=Adwaita
fi

while read -r link target; do
    # shellcheck disable=SC2059
    ln -sfn "$(printf "$target" "$v")" "$cfg/$link"
done <<EOF
hypr/rime-colors.lua         rime-colors-%s.lua
tmux/colors.conf             colors-%s.conf
btop/themes/rime-auto.theme  %s.theme
qt6ct/colors/current.conf    %s.conf
fastfetch/logo.png           cachyos-%s.png
EOF

gsettings set org.gnome.desktop.interface color-scheme "$scheme" 2>/dev/null
gsettings set org.gnome.desktop.interface gtk-theme "$gtk" 2>/dev/null
gsettings set org.gnome.desktop.interface icon-theme "$icons" 2>/dev/null
[ -f "$cfg/gtk-3.0/settings.ini" ] && sed -i "s/^gtk-theme-name=.*/gtk-theme-name=$gtk/; s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$prefer_dark/; s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$icons/" "$cfg/gtk-3.0/settings.ini"
[ -f "$cfg/gtk-4.0/settings.ini" ] && sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$prefer_dark/; s/^gtk-icon-theme-name=.*/gtk-icon-theme-name=$icons/" "$cfg/gtk-4.0/settings.ini"

hyprctl reload >/dev/null 2>&1

pkill -USR2 -x btop 2>/dev/null
for sock in "${TMUX_TMPDIR:-/tmp}/tmux-$(id -u)"/*; do
    if [ -S "$sock" ]; then
        tmux -S "$sock" source-file "$cfg/tmux/colors.conf" 2>/dev/null
        tmux -S "$sock" source-file -q "$cfg/tmux/layout.conf" 2>/dev/null
    fi
done
command -v fish >/dev/null 2>&1 && fish -c "set -U rime_color_theme $tone" 2>/dev/null
for sock in "${XDG_RUNTIME_DIR:-/tmp}"/nvim.*; do
    [ -S "$sock" ] && timeout 2 nvim --server "$sock" --remote-expr "execute('colorscheme $v')" >/dev/null 2>&1
done
exit 0
