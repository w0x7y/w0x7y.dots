#!/bin/sh
set -eu

SRC="$(cd "$(dirname "$0")" && pwd)"
COMPOSITOR="${1:-}"
if [ -z "$COMPOSITOR" ]; then
    if [ -x /usr/bin/start-hyprland ]; then COMPOSITOR=hyprland; else COMPOSITOR=sway; fi
fi
case "$COMPOSITOR" in
    sway) launcher=/usr/bin/sway ;;
    hyprland) launcher=/usr/bin/start-hyprland ;;
    *) echo "Usage: $0 [sway|hyprland]" >&2; exit 2 ;;
esac
[ -x "$launcher" ] || { echo "Missing $launcher" >&2; exit 1; }
TARGET_USER="${SUDO_USER:-}"
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = root ]; then
    TARGET_USER="$(awk -F: '$3 >= 1000 && $3 < 65534 && $7 !~ /(nologin|false)$/ { print $1; exit }' /etc/passwd)"
fi
if [ -z "$TARGET_USER" ]; then
    echo "Error: could not detect target login user (run via sudo as your user)" >&2
    exit 1
fi
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
if [ -z "$TARGET_HOME" ] || [ ! -d "$TARGET_HOME" ]; then
    echo "Error: home directory not found for user '$TARGET_USER'" >&2
    exit 1
fi
BIN="$TARGET_HOME/.cache/crabshell-greeter/target/release/rime-greeter"

[ -f /etc/greetd/config.toml.bak-noctalia ] || cp -a /etc/greetd/config.toml /etc/greetd/config.toml.bak-noctalia

install -m 755 "$BIN" /usr/local/bin/rime-greeter
install -m 755 "$SRC/rime-greeter-session" /usr/local/bin/rime-greeter-session
install -m 644 "$SRC/rime-greeter-hyprland.lua" /etc/greetd/rime-greeter-hyprland.lua
install -m 644 "$SRC/rime-greeter-sway.conf" /etc/greetd/rime-greeter-sway.conf

install -d -m 775 -o "$TARGET_USER" -g greeter /var/cache/rime-greeter
# Write as the desktop user because this cache is user-writable.
write_cache() {
    printf '%s\n' "$2" | runuser -u "$TARGET_USER" -- sh -ec '
        tmp=$(mktemp /var/cache/rime-greeter/.tmp.XXXXXX)
        cat > "$tmp"
        chmod 644 "$tmp"
        mv -fT "$tmp" "/var/cache/rime-greeter/$1"
    ' sh "$1"
}

write_cache user "$TARGET_USER"
write_cache variant "$(cat "$TARGET_HOME/.local/state/rime/variant" 2>/dev/null || echo rime)"
write_cache layout "$(cat "$TARGET_HOME/.local/state/dots-layout/crabshell" 2>/dev/null || echo rime)"

install -m 644 "$SRC/greetd-config.toml" /etc/greetd/config.toml
if [ "$COMPOSITOR" = sway ]; then
    sed -i 's|rime-greeter-session"|rime-greeter-session sway"|' /etc/greetd/config.toml
fi
