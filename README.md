# dots, w0x7y special

my configs in one repo. [rime](https://github.com/w0x7y/rime) colors across every app, with two swappable desktop layouts (`rime` and `minimal`)

![ghostty running tmux, with nvim beside a shell](tmux/screenshots/tmux.png)

ghostty, tmux and nvim together

### install

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cd w0x7y.dots
just link
```

`just link` (or `./scripts/layout.sh link`) symlinks all configs (`hyprland` or `sway`, `crabshell`, `crabshell-greeter`, `kitty`, `ghostty`, `tmux`, `fish`, `nvim`, `vis`, `vesktop`, `librewolf`) into `~/.config/` and installs `~/.local/bin/dots-layout`.

for `vis`, also follow its [install instructions](vis/#install) to clone `vis-plug` and build the tree-sitter module. for [crabshell-greeter](crabshell-greeter/), run `just install-greeter sway` or `just install-greeter hyprland` once, including when upgrading an older greeter. Zed and VSCodium stay manual merges (see below). each readme lists its own dependencies.

### switching themes and layouts

the desktop switches along two independent axes: layout (shape, font, blur, animations) and color variant (dark `rime` or light `rime-frost`).

`dots-layout` (or `just` from the repo root) handles layout switching across all eight managed apps and reloads running apps live where possible:

```sh
dots-layout status             # show active layout per app
dots-layout use rime           # switch every app to rime
dots-layout use minimal        # switch every app to minimal
dots-layout swap kitty minimal # mix and match a single app
dots-layout pick               # pick a full profile or single app with fzf
```

| layout | font | look | opacity and motion |
| --- | --- | --- | --- |
| `rime` | Maple Mono NF | rounded corners, floating glass islands, pill status bars, icons | 0.62 dark / 0.66 light glass, blur, shadows, spring animations |
| `minimal` | IosevkaTerm Nerd Font Mono | 0px corners, flush opaque top bar, flat square bars, text-only indicators | 0.92 terminal/VSCodium, no blur, shadows, animations or hover highlights |

on Sway and Hyprland, `dots-layout use minimal`, `dots-layout use rime` and individual `crabshell` swaps update the next greetd login screen. `dots-layout status` shows the saved greeter layout.

to flip dark and light (`rime` and `rime-frost`) inside either layout, run `~/.config/hypr/scripts/theme.sh` (or click the theme toggle in the crabshell control center). it updates `~/.local/state/rime/variant` and recolors Hyprland, crabshell, Kitty, Ghostty, tmux, Neovim, vis, LibreWolf, GTK, Qt, btop, fish and the greeter.

### formatting

in neovim and vis, press `=` in normal mode to format the current buffer. saving skips the formatter.

for Zed and VSCodium, merge the settings and keybinding overrides into your existing user files. use `Ctrl+Shift+P` and choose **editor: format** in Zed or **Format Document** in VSCodium.

| editor | overrides | user config directory |
| --- | --- | --- |
| Zed | [settings](zed/settings.json), [keymap](zed/keymap.json) | `~/.config/zed/` |
| VSCodium | [settings](vscodium/settings.json), [keybindings](vscodium/keybindings.json) | `~/.config/VSCodium/User/` |

### what's in it

~ [hyprland](hyprland/), native Lua Hyprland config split by topic, with `rime` and `minimal` layouts, dark/light switcher and screenshot helper\
~ [sway](sway/), `rime` and `minimal` layouts for borders, gaps, corners and effects, to include from your own SwayFX config\
~ [crabshell](crabshell/), two Rust Wayland desktop shells (`rime` frosted glass islands and `minimal` flat text-first bar) with shared IPC and dark/light state\
~ [crabshell-greeter](crabshell-greeter/), `greetd` Wayland login screen that follows the active `rime`/`minimal` layout and dark/light variant, with a session picker\
~ [kitty](kitty/), default terminal with auto dark/light themes, 0.62 glass in `rime` and 0.92 in `minimal`\
~ [ghostty](ghostty/), maple mono and a 0.62 frosted-glass background\
~ [tmux](tmux/), top bar that swaps between rounded pills (`rime`) and square blocks (`minimal`), plus alt keys that skip the prefix\
~ [fish](fish/), quiet startup, minimal `~ $` prompt, auto-closing brackets, man pages through bat and only the aliases i use\
~ [nvim](nvim/), neovim with one file per feature, lsp, completion, revo support and hot-reloaded `rime`/`minimal` layouts\
~ [vis](vis/), vis with tree-sitter, lsp and semantic tokens, manual formatting, git signs and blame, indent guides, oil-style folder editing, cursor shapes by mode, revo and swappable status-bar layouts\
~ [vesktop](vesktop/), stripped-down Discord `quickCss.css` with variable-driven `rime` and `minimal` layouts\
~ [librewolf](librewolf/), Rime and Rime Frost `userChrome.css` with swappable rounded and 0px layouts

### layout

```text
scripts/layout.sh  layout switcher (linked as ~/.local/bin/dots-layout)
justfile           just wrapper for scripts/layout.sh
hyprland/          Hyprland Lua config, layouts and theme/screenshot scripts
sway/              SwayFX layouts
crabshell/         rime and minimal Wayland shells in Rust
crabshell-greeter/ greetd login screen (follows active layout and dark/light variant)
kitty/             Kitty config, auto themes and layouts
ghostty/           Ghostty config, themes and premul shader
tmux/              tmux config, colors and layouts
fish/              fish shell config, theme and functions
nvim/              Neovim config and layouts
vis/               vis config, bundled plugins and layouts
vesktop/           Vesktop quickCss and layouts
librewolf/         LibreWolf userChrome and layouts
zed/               Zed formatting overrides
vscodium/          VSCodium formatting overrides
LICENSE            mit, for everything but the plugins below
```

vis-lspc, vis-modal, vis-autoclose and vis-colorizer in `vis/plugins/`, and autopair in `fish/`, come from other people and keep their own licenses

_license: [mit](./LICENSE)_
