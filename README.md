# dots, w0x7y special

my configs in one repo. [rime](https://github.com/w0x7y/rime) colors in all of them

![ghostty running tmux, with nvim beside a shell](tmux/screenshots/tmux.png)

ghostty, tmux and nvim together

### install

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cp -r w0x7y.dots/{nvim,ghostty,tmux,fish} ~/.config/
```

copy only the folders you want. for vis, follow its [install instructions](vis/#install) to set up vis-plug and build the tree-sitter module. each readme lists its dependencies

### formatting

in neovim and vis, press `=` in normal mode to format the current buffer. saving skips the formatter.

for Zed and VSCodium, merge the settings and keybinding overrides into your existing user files. use `Ctrl+Shift+P` and choose **editor: format** in Zed or **Format Document** in VSCodium.

| editor | overrides | user config directory |
| --- | --- | --- |
| Zed | [settings](zed/settings.json), [keymap](zed/keymap.json) | `~/.config/zed/` |
| VSCodium | [settings](vscodium/settings.json), [keybindings](vscodium/keybindings.json) | `~/.config/VSCodium/User/` |

### what's in it

~ [nvim](nvim/), neovim with one file per feature, lsp, completion and revo support\
~ [vis](vis/), vis with tree-sitter, lsp and semantic tokens, manual formatting, git signs and blame, indent guides, oil-style folder editing, cursor shapes by mode and revo\
~ [ghostty](ghostty/), maple mono and a see-through background\
~ [tmux](tmux/), a plain bar on top and alt keys that skip the prefix\
~ [fish](fish/), auto-closing brackets, man pages through bat and only the aliases i use

### layout

```text
nvim/      neovim
vis/       vis
ghostty/   ghostty
tmux/      tmux
fish/      fish
zed/       Zed formatting overrides
vscodium/  VSCodium formatting overrides
LICENSE    mit, for everything but the plugins below
```

vis-lspc, vis-modal, vis-autoclose and vis-colorizer in `vis/plugins/`, and autopair in `fish/`, come from other people and keep their own licenses

_license: [mit](./LICENSE)_
