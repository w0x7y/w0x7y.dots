# crabshell-greeter, w0x7y special

my [greetd](https://sr.ht/~kennylevinsen/greetd/) Wayland login screen built on `crabshell` and launched inside a standalone Sway or Hyprland session. switches between `rime` and `minimal` layouts without needing `sudo` on every swap.

needs `greetd`, Sway (with `swaymsg`) or Hyprland `0.57`+, a Rust toolchain, and the fonts for the layouts you use (`Maple Mono NF` for `rime`, `IosevkaTerm Nerd Font Mono` for `minimal`).

from the repo root, install once or update an older greeter with:

```sh
just install-greeter sway
```

use `just install-greeter hyprland` for Hyprland. the recipe builds as your user, then runs `sudo ./install.sh` with the selected compositor. this replaces the system greetd config and binaries without restarting your session. `just link` separately links the source directory, moving an existing local directory to `~/.config/crabshell-greeter.backup.*` first.

`install.sh` detects your username from `SUDO_USER` (falling back to the first regular login user in `/etc/passwd`), backs up `/etc/greetd/config.toml`, installs `/usr/local/bin/rime-greeter`, `/usr/local/bin/rime-greeter-session`, `/etc/greetd/rime-greeter-hyprland.lua` `/etc/greetd/rime-greeter-sway.conf` and `/etc/greetd/config.toml`, and sets `/var/cache/rime-greeter` to `775 <user>:<greeter group>` so user scripts can update `variant` and `layout` later without `sudo`. it runs the greeter as the `greeter` user (Arch) or `greetd` (Gentoo) and keeps the `vt` from your current greetd config, so Gentoo stays on vt 7 next to its tty1-6 gettys.

### what's in it

~ auto-detects the default login user from `/var/cache/rime-greeter/user` (written by `install.sh` and updated on login) or the first regular user in `/etc/passwd`\
~ follows `/var/cache/rime-greeter/layout` (`rime` or `minimal`, written by `dots-layout swap crabshell <name>`) and `/var/cache/rime-greeter/variant` (`rime` or `rime-frost`, written by `hyprland/scripts/theme.sh`)\
~ `rime` mode: blurred wallpaper, Maple Mono NF, glass avatar badge and password pill\
~ `minimal` mode: flat opaque `mantle` backdrop, IosevkaTerm Nerd Font Mono, same vertical rhythm as `rime`, compact `190x34` transparent password box with inline keyboard layout\
~ bottom-left session picker discovers `.desktop` files in `/usr/share/wayland-sessions` and `/usr/share/xsessions` and remembers your last choice in `/var/cache/rime-greeter/session`\
~ starts Sway through `/usr/local/bin/start-sway` when that wrapper exists, so systems without systemd get a D-Bus session bus (notifications need it)\
~ bottom-right reboot and power-off controls\
~ `us,il` keyboard layouts toggled with Caps Lock, shown live inside the password bar

### layout

```text
src/main.rs                greetd IPC client, session discovery, rime and minimal UIs
Cargo.toml / Cargo.lock    rime-greeter crate (crabshell 0.16.2)
install.sh                 one-time root installer for binary, greetd config and cache dir
greetd-config.toml         /etc/greetd/config.toml running rime-greeter-session on vt 1
rime-greeter-session       sets up XDG_RUNTIME_DIR and launches sway or start-hyprland
rime-greeter-sway.conf     standalone Sway config that starts rime-greeter and exits
rime-greeter-hyprland.lua  minimal Hyprland config that starts rime-greeter and exits
```

_license: [mit](../LICENSE)_
