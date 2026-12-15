# vesktop, w0x7y special

my [Vesktop](https://github.com/Vencord/Vesktop) `quickCss.css`. strips Discord down to daily essentials and drives font, corner radii and card gaps from `:root` variables so `rime` and `minimal` swap live

### install

colors come from your active Rime theme file in `~/.config/vesktop/themes/`.

use the repo layout switcher to generate `~/.config/vesktop/settings/quickCss.css` (Vesktop reloads it live):

```sh
just link
dots-layout swap vesktop rime
dots-layout swap vesktop minimal
```

`dots-layout` concatenates `quickCss.css` plus `layouts/<name>.css` into `~/.config/vesktop/settings/quickCss.css`.

### layouts

~ `rime`: Maple Mono NF, 12px cards, 8px rows/menus, 999px pill buttons/search/badges, 8px card gaps, 11px Read All button\
~ `minimal`: IosevkaTerm Nerd Font Mono, 0px corner radius across every element and Discord radius token, 4px gaps, drop shadows disabled, 13px Read All button

### what's in it

~ hides the title bar and window buttons, scrollbars (scrolling still works), Add Server and Discover, DM search, Nitro/Shop/Quests, Active Now, GIF/sticker/gift/Apps buttons and input/output device pickers\
~ hides avatar decorations, server tags, nameplates and profile video banners\
~ turns the channel list and main pane into bordered cards with consistent gaps and radii controlled by `--rime-font`, `--rime-radius`, `--rime-radius-small`, `--rime-radius-pill` and `--rime-gap`

### layout

```text
quickCss.css         base chrome cleanup and variable-driven rules
layouts/rime.css     Maple Mono NF, rounded cards and pills, 8px gaps
layouts/minimal.css  IosevkaTerm Nerd Font Mono, 0px corners, 4px gaps, no shadows
```

_license: [mit](../LICENSE)_
