#!/bin/sh
set -eu

SRC="$(cd "$(dirname "$0")" && pwd)"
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
install -m 644 "$SRC/greetd-config.toml" /etc/greetd/config.toml

install -d -m 775 -o "$TARGET_USER" -g greeter /var/cache/rime-greeter
printf '%s\n' "$TARGET_USER" > /var/cache/rime-greeter/user
chown "$TARGET_USER:greeter" /var/cache/rime-greeter/user
chmod 644 /var/cache/rime-greeter/user

VARIANT=$(cat "$TARGET_HOME/.local/state/rime/variant" 2>/dev/null || echo rime)
printf '%s\n' "$VARIANT" > /var/cache/rime-greeter/variant
chown "$TARGET_USER:greeter" /var/cache/rime-greeter/variant
chmod 644 /var/cache/rime-greeter/variant

LAYOUT=$(cat "$TARGET_HOME/.local/state/dots-layout/crabshell" 2>/dev/null || echo rime)
printf '%s\n' "$LAYOUT" > /var/cache/rime-greeter/layout
chown "$TARGET_USER:greeter" /var/cache/rime-greeter/layout
chmod 644 /var/cache/rime-greeter/layout
