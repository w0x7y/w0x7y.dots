# hyprland, w0x7y special

my native Lua [Hyprland](https://hypr.land) config (`hyprland.lua`). split by concern under `config/`, with [rime](https://github.com/w0x7y/rime) dark/light colors and swappable `rime` and `minimal` layouts

### install

needs Hyprland `0.57`+ (with Lua config support), [crabshell](../crabshell/), `uwsm`, `grim`, `slurp`, `wl-copy`, `notify-send` and `hyprpicker`.

link from the repo root:

```sh
just link
```

this symlinks `hyprland.lua`, `xdph.conf`, `config/`, `layouts/`, `scripts/` and the color files into `~/.config/hypr/`, initializes `rime-colors.lua` and `layout.lua` if missing, and lets `dots-layout` reload Hyprland live.

edit `config/variables.lua` and `config/monitors.lua` for your monitor name, default apps and refresh rate.

### layouts

`hyprland.lua` loads `layout.lua` (symlinked to `layouts/rime.lua` or `layouts/minimal.lua`). swap live with `dots-layout swap hyprland <rime|minimal>` (runs `hyprctl reload`):

~ `rime`: 10px window rounding, 3px/6px gaps, 2px borders, 2-pass blur with `xray`, drop shadows, quick bezier animations, VSCodium at `0.62` opacity\
~ `minimal`: 0px rounding, 2px/4px gaps, 1px borders, blur, shadows and animations off, VSCodium overridden to `0.92` opacity

### dark and light (`scripts/theme.sh`)

`~/.config/hypr/scripts/theme.sh` switches between `rime` (dark) and `rime-frost` (light):

```sh
~/.config/hypr/scripts/theme.sh        # toggle
~/.config/hypr/scripts/theme.sh dark   # rime
~/.config/hypr/scripts/theme.sh light  # rime-frost
~/.config/hypr/scripts/theme.sh apply  # re-apply saved variant
```

it writes `~/.local/state/rime/variant` (and `/var/cache/rime-greeter/variant` when writable), flips color symlinks for Hyprland, tmux, btop, qt6ct and fastfetch, sets GTK/GNOME color-scheme and icon themes, reloads Hyprland, tmux and btop, updates fish's `rime_color_theme` universal variable and switches running Neovim instances live.

### keys

main modifier is `Super`. apps launch through `uwsm app -- ` (`launchPrefix` in `config/binds.lua`).

| key | does |
| --- | --- |
| `Super+T` | terminal (`kitty`) |
| `Super+E` | file manager (`dolphin`) |
| `Super+Enter` | editor (`zeditor`) |
| `Super+W` | browser (`librewolf`) |
| `Super+C` / `XF86Calculator` | calculator (`gnome-calculator`) |
| `Ctrl+Shift+Esc` | `btop` in kitty |
| `Super+Space` | crabshell app launcher |
| `Super+V` | crabshell clipboard history |
| `Super+A` | crabshell dashboard |
| `Super+Z` | crabshell control center |
| `Super+N` | crabshell notification center |
| `Super+Shift+W` | crabshell wallpaper picker |
| `Alt+Tab` / `Alt+Shift+Tab` | crabshell window switcher |
| `Super+Esc` | crabshell lock screen |
| `Super+Q` / `Super+D` / `Super+F` | close / toggle float / fullscreen |
| `Super+H/J/K/L` | move focus (add `Shift` to move window) |
| `Super+1` to `Super+5`, `Super+G` | switch workspace or `gaming` workspace (add `Shift` to move window) |
| `Super+S` / `Super+Shift+S` | toggle scratchpad / send window to scratchpad |
| `Print` / `Shift+Print` | region or full-screen screenshot (`scripts/screenshot.sh`) |
| `Super+P` | pick color with `hyprpicker` to clipboard |

### what's in it

~ native Lua config split across `config/` (`variables`, `monitors`, `workspaces`, `inputs`, `misc`, `binds`, `windowrules`, `autostart`)\
~ `us,il` keyboard layouts toggled with Caps Lock, flat pointer acceleration, 300ms repeat delay at 50/s\
~ terminal swallowing for `kitty` and `ghostty`, direct scanout, zero XWayland scaling, middle-click paste off\
~ five persistent workspaces (`1` to `5`) plus a dedicated `gaming` workspace that auto-routes Steam games and `gamescope`\
~ layer rules blurring crabshell `rime-island`, `rime-panel`, `rime-toast` and `rime-osd` surfaces while keeping shadows, catcher, picker and wallpaper unblurred\
~ `scripts/screenshot.sh` saves PNGs to `~/Pictures/Screenshots/`, copies them to the clipboard and sends a notification

### layout

```text
hyprland.lua                  entry point: config/, layout.lua, rime-colors.lua
layouts/rime.lua              rounded corners, blur, shadows and animations
layouts/minimal.lua           0px corners, no blur/shadows/animations, 0.92 VSCodium
rime-colors-rime.lua          dark border and shadow colors
rime-colors-rime-frost.lua    light border and shadow colors
xdph.conf                     xdg-desktop-portal-hyprland settings
config/variables.lua          default apps, monitor name, workspace count
config/monitors.lua           monitor mode and scale
config/workspaces.lua         persistent workspaces 1-5 and gaming
config/inputs.lua             keyboard layout (us,il), repeat rate, flat mouse
config/misc.lua               dwindle, swallowing, direct scanout, xwayland
config/binds.lua              keybinds and crabshell IPC calls
config/windowrules.lua        gaming, floating modals, crabshell blur, VSCodium opacity
config/autostart.lua          xhost rule for root XWayland apps
scripts/theme.sh              dark/light switcher across the desktop
scripts/screenshot.sh         grim + slurp screenshot helper
```

_license: [mit](../LICENSE)_
