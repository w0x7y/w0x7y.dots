# crabshell-greeter, w0x7y special

my [greetd](https://sr.ht/~kennylevinsen/greetd/) Wayland login screen built on `crabshell` and launched inside a minimal Hyprland `0.57` session. switches between `rime` and `minimal` layouts and `rime` / `rime-frost` colors automatically without needing `sudo` on every swap

### install

needs `greetd`, Hyprland `0.57`+, a Rust toolchain, and the fonts for the layouts you use (`Maple Mono NF` for `rime`, `IosevkaTerm Nerd Font Mono` for `minimal`).

`just link` symlinks `~/.config/crabshell-greeter` to this directory. build and install once (run `sudo ./install.sh` as your login user so `SUDO_USER` is detected):

```sh
cd crabshell-greeter
CARGO_TARGET_DIR="$HOME/.cache/crabshell-greeter/target" cargo build --release
sudo ./install.sh
```

`install.sh` detects your username from `SUDO_USER` (falling back to the first regular login user in `/etc/passwd`), backs up `/etc/greetd/config.toml`, installs `/usr/local/bin/rime-greeter`, `/usr/local/bin/rime-greeter-session`, `/etc/greetd/rime-greeter-hyprland.lua` and `/etc/greetd/config.toml`, and sets `/var/cache/rime-greeter` to `775 <user>:greeter` so user scripts can update `variant` and `layout` later without `sudo`.

### what's in it

~ auto-detects the default login user from `/var/cache/rime-greeter/user` (written by `install.sh` and updated on login) or the first regular user in `/etc/passwd`\
~ follows `/var/cache/rime-greeter/layout` (`rime` or `minimal`, written by `dots-layout swap crabshell <name>`) and `/var/cache/rime-greeter/variant` (`rime` or `rime-frost`, written by `hyprland/scripts/theme.sh`)\
~ `rime` mode: blurred wallpaper, Maple Mono NF, glass avatar badge and password pill\
~ `minimal` mode: flat opaque `mantle` backdrop, IosevkaTerm Nerd Font Mono, same vertical rhythm as `rime`, compact `190x34` transparent password box with inline keyboard layout\
~ bottom-left session picker discovers `.desktop` files in `/usr/share/wayland-sessions` and `/usr/share/xsessions` and remembers your last choice in `/var/cache/rime-greeter/session`\
~ bottom-right reboot and power-off controls\
~ `us,il` keyboard layouts toggled with Caps Lock (from `rime-greeter-hyprland.lua`), shown live inside the password bar

### layout

```text
src/main.rs                greetd IPC client, session discovery, rime and minimal UIs
Cargo.toml / Cargo.lock    rime-greeter crate (crabshell 0.16.2)
install.sh                 one-time root installer for binary, greetd config and cache dir
greetd-config.toml         /etc/greetd/config.toml running rime-greeter-session on vt 1
rime-greeter-session       sets up XDG_RUNTIME_DIR and launches start-hyprland
rime-greeter-hyprland.lua  minimal Hyprland config that starts rime-greeter and exits
```

_license: [mit](../LICENSE)_
