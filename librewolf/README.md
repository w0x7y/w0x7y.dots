# librewolf, w0x7y special

my [LibreWolf](https://librewolf.net/) `userChrome.css`. [rime](https://github.com/w0x7y/rime) dark and light browser colors following the system color scheme, with swappable `rime` and `minimal` shapes

### install

in LibreWolf, open `about:config` and set `toolkit.legacyUserProfileCustomizations.stylesheets` to `true`, and pick the built-in **System theme - auto** theme.

then apply a layout with the repo switcher (restart LibreWolf to load changes):

```sh
just link
dots-layout swap librewolf rime
dots-layout swap librewolf minimal
```

`dots-layout` finds your default profile in `~/.config/librewolf/librewolf/profiles.ini` (or `~/.librewolf/profiles.ini`) and writes `userChrome.css` plus `layouts/<name>.css` into `<profile>/chrome/userChrome.css`.

### layouts

~ `rime`: rounded chrome (`8px` buttons, `9px` tabs with soft selected-tab shadow, `10px` panels/popups, full pill URL bar)\
~ `minimal`: `0px` corners across buttons, tabs, URL bar, menus, panels and sidebar, no selected-tab shadow, and IosevkaTerm Nerd Font Mono across the browser UI

### what's in it

~ automatic Rime (dark) and Rime Frost (light) palette via `@media (prefers-color-scheme)` matching `hyprland/scripts/theme.sh`\
~ flat inactive tabs with a raised selected tab in the base color and vertical tab spacing (`3px`)

### layout

```text
userChrome.css       dark/light Rime palette and shared tab/toolbar chrome
layouts/rime.css     rounded corners, soft selected-tab shadow and pill URL bar
layouts/minimal.css  0px corners, flat tabs and IosevkaTerm Nerd Font Mono
```

_license: [mit](../LICENSE)_
