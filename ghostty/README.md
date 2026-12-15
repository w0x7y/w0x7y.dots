# ghostty, w0x7y special

my [ghostty](https://ghostty.org) config. [rime](https://github.com/w0x7y/rime) colors and maple mono

### install

needs ghostty and the [maple mono nf](https://github.com/subframe7536/maple-font) font. made on ghostty `1.4`

link from the repo root:

```sh
just link
```

or copy standalone:

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cp -r w0x7y.dots/ghostty ~/.config/
```

### what's in it

~ rime colors, following the system: `themes/rime` in dark mode and `themes/rime-frost` in light mode, rime's ghostty ports, unedited\
~ maple mono nf at size 18\
~ the background is 62% opaque and blurred, so the wallpaper shows through as frosted glass. `shaders/premul-fix.glsl` blends it in srgb, which stops light themes coming out too bright\
~ 10 points of padding, balanced so leftover space spreads evenly around the text\
~ a desktop notification when a command finishes while ghostty isn't focused\
~ a steady cursor and no size overlay while resizing

### layout

```text
config.ghostty            font, padding, opacity and notifications
themes/rime               rime's dark colors
themes/rime-frost         rime's light colors
shaders/premul-fix.glsl   srgb blending for the translucent background
```

_license: [mit](../LICENSE)_
