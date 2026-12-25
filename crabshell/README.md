# crabshell, w0x7y special

two Rust Wayland desktop shells built on `crabshell`: `rime` (floating frosted-glass islands) and `minimal` (flat 0px opaque bar and panels). both read `~/.local/state/rime/variant` so dark (`rime`) and light (`rime-frost`) recolor live, and both expose the same IPC interface.

### install

needs `crabshell` 1.4 or newer installed (on `$PATH` or `~/.cargo/bin/crabshell`), a Rust toolchain, and the fonts for the layouts you use (`Maple Mono NF` for `rime`, `IosevkaTerm Nerd Font Mono` for `minimal`).

switch shells with the repo layout script:

```sh
just link
dots-layout swap crabshell rime
dots-layout swap crabshell minimal
```

`dots-layout` calls `crabshell use <dir>`, records the active shell in `~/.local/state/dots-layout/crabshell`, and writes `/var/cache/rime-greeter/layout` (when writable) so the [greetd login greeter](../crabshell-greeter/) follows the active layout on next login.

### the two shells

| feature | `rime/` | `minimal/` |
| --- | --- | --- |
| font | Maple Mono NF | IosevkaTerm Nerd Font Mono |
| bar | floating 34px glass islands (workspaces, now playing, clock, status/tray) | full-width flush 36px opaque strip with 1px bottom hairline |
| surfaces | 0.62 dark / 0.66 light blurred glass, rounded corners, drop shadows | solid opaque flat surfaces, 0px corners, no blur, shadows or hover flashes |
| motion | damped spring animations | zero animations |
| notifications | top-right glass toasts, top-left notification center | far-left `-` / `*` / `!` bar indicator, 320px top-left center, 320px top-right toasts with 2px draining fuse (`*`, `HOLD`, `PIN`) |
| tray | icon tray inside the status island | collapsible `<` / `>` uppercase text labels |
| control center | volume/mic/app sliders, Wi-Fi/Bluetooth drawers, theme toggle, wallpaper button, 5-button power row | compact 320px panel, inline sliders, Wi-Fi/Bluetooth drawers, `DARK`/`LIGHT` toggle, `OUT`/`REB`/`OFF` |
| launchers | glass app/clipboard/calc launcher, visual thumbnail `Alt+Tab` switcher, slanted wallpaper picker | 440px app/clipboard/wallpaper launchers (no counts or descriptions), 164px app-name-only `Alt+Tab` switcher |
| wallpapers | `~/Pictures/Wallpapers/rime/` with 1080p JPEG previews | `~/Pictures/Wallpapers/minimal/` rendered losslessly |
| lock screen | blurred wallpaper, glass avatar and password pill, locks again if the shell crashes while locked | flat `mantle` backdrop, Rime-aligned vertical rhythm, floating 190x34 transparent password input with inline keyboard layout, locks again if the shell crashes while locked |

### ipc

both shells register the same commands (`crabshell ipc <target> <fn> [args]`), called by [hyprland/config/binds.lua](../hyprland/config/binds.lua):

```sh
crabshell ipc shell toggle dash|cc|notifs|launcher|picker|switcher
crabshell ipc shell launcher apps|clip
crabshell ipc shell switcher next|prev|toggle
crabshell ipc shell close
crabshell ipc shell wallpaper [restore|match|<path>]
crabshell ipc weather set <place> | clear | get
crabshell ipc osd volume
crabshell ipc lock lock
```

### layout

```text
rime/                   frosted-glass shell crate
  src/bar/              workspaces, now_playing, clock, status + tray islands
  src/components/       island, panel_shell, shadow and glass surface helpers
  src/panels/           dash, cc, notif_center, toasts, launcher, picker, switcher, osd, lock, polkit, bt_agent
  src/services/         audio, battery, brightness, bt, kbd, media, net, notifs, power, session, walls, weather
  src/theme.rs          rime / rime-frost palette (0.62 / 0.66 glass) and springs
minimal/                flat 0px text-first shell crate
  src/bar/mod.rs        flush top bar, -/*/! indicator, workspaces, clock, text tray, status
  src/components/       flat panel shell and helpers
  src/panels/           dash, cc, notif_center, toasts, launcher, picker, switcher, osd, lock, polkit, bt_agent
  src/services/         audio, battery, bt, kbd, net, notifs, power, session, walls, weather
  src/theme.rs          opaque flat rime / rime-frost palette and IosevkaTerm metrics
```

_license: [mit](../LICENSE)_
