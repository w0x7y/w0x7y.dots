# kitty, w0x7y special

my [kitty](https://sw.kovidgoyal.net/kitty/) config (default terminal in Hyprland). [rime](https://github.com/w0x7y/rime) auto dark/light colors and swappable `rime` and `minimal` layouts

### install

needs kitty, [Maple Mono NF](https://github.com/subframe7536/maple-font) (for `rime`) and IosevkaTerm Nerd Font Mono (for `minimal`).

recommended via the repo switcher (links `~/.config/kitty/` and enables live reloads):

```sh
just link
```

or copy standalone:

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cp -r w0x7y.dots/kitty ~/.config/
ln -sfn layouts/rime.conf ~/.config/kitty/layout.conf
```

### layouts

`kitty.conf` includes `layout.conf` at the end. `dots-layout swap kitty <rime|minimal>` flips the symlink and sends `SIGUSR1` to reload every open kitty window live:

~ `rime`: Maple Mono NF at 18, 10px padding, `0.62` background opacity (matching crabshell bar islands), blur on, bar cursor\
~ `minimal`: IosevkaTerm Nerd Font Mono at 18, 4px padding, `0.92` background opacity, blur off, block cursor

### what's in it

~ automatic dark/light colors via `dark-theme.auto.conf` (rime), `light-theme.auto.conf` (rime-frost) and `no-preference-theme.auto.conf` (rime), following the system color scheme\
~ `placement_strategy center` spreads leftover window space evenly around the text grid\
~ steady cursor (`cursor_blink_interval 0`)\
~ desktop notification when a command finishes while kitty is unfocused

### layout

```text
kitty.conf                    base settings, includes layout.conf
layouts/rime.conf             Maple Mono NF, 10px padding, 0.62 opacity, blur on, beam cursor
layouts/minimal.conf          IosevkaTerm Nerd Font Mono, 4px padding, 0.92 opacity, blur off, block cursor
dark-theme.auto.conf          rime dark palette
light-theme.auto.conf         rime-frost light palette
no-preference-theme.auto.conf fallback dark palette
```

_license: [mit](../LICENSE)_
