# vis, w0x7y special

my [vis](https://github.com/martanne/vis) config. [rime](https://github.com/w0x7y/rime) colors, tree-sitter, lsp and [revo](https://github.com/if-not-nil/revo) support

![vis with rime: git signs on a shaded strip before the line numbers, indent guides, an undefined global's warning after its line and the cursor line's blame](screenshots/rime.png)

a removed line (red), a changed line (blue) and three new lines (green) since the git index, an undefined global's warning after its line, indent guides, and the cursor line's last commit

### install

needs vis `0.9` or a later git build, `git`, `fd`, `fzf`, a C compiler, `libtree-sitter` and the Lua headers matching your vis build. the cursor shapes need a build after `0.9`. the thin git sign glyphs, inline blame and diagnostics, and the completion and definition popups use `win:text_pos`. on arch, build it from [vis-plugins-w0x7y's PKGBUILD](https://github.com/w0x7y/vis-plugins-w0x7y/blob/main/pkgbuild/PKGBUILD) (`makepkg -si`), which replaces `vis`. on gentoo, emerge `app-editors/vis::w0x7y` from [its overlay](https://github.com/w0x7y/vis-plugins-w0x7y/tree/main/gentoo). both also build in vis-cursorshape's patch, which keeps the cursor from flickering through the line numbers while vis draws

windows open side by side by default. on stock vis, indent guides shade a cell with a muted rime color, `<C-space>` opens the completion picker in `fzf` (falling back to `vis-menu`), and `K` opens a definition or hover preview using the current window layout.

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cd w0x7y.dots
VIS_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/vis"
mkdir -p "$VIS_CONFIG/plugins"
if [ ! -f "$VIS_CONFIG/plugins/vis-plug/init.lua" ]; then
  git clone --depth 1 https://github.com/erf/vis-plug "$VIS_CONFIG/plugins/vis-plug"
fi
cp -R vis/. "$VIS_CONFIG/"
make -C "$VIS_CONFIG/plugins/vis-ts-highlight"
```

for an existing checkout, run `git pull --ff-only` from the dotfiles repo and use the steps from the `VIS_CONFIG` line onward. back up your current config first if you've edited it locally.

vis-plug clones vis-gitsigns, vis-indent-guides, vis-cursorshape, vis-smartindent and vis-diredit on first launch. use `:plug-list` to see their checkouts and `:plug-outdated` / `:plug-update` to check for or apply updates. the other plugins load from the copies bundled here.

language servers and formatters run from `$PATH`. `vis-ts-highlight` reuses neovim's installed parsers and queries automatically if present, and falls back to vis's lpeg lexers otherwise

### keys

leader is `<space>`

| key                       | does                                          |
| ------------------------- | --------------------------------------------- |
| `<leader>ff`              | find files (fzf), `<C-v>` opens in a split    |
| `<leader>e`               | edit this file's folder as a buffer (diredit) |
| `<leader>y` / `<leader>p` | copy the selection / paste, system clipboard  |
| `<Tab>` / `<S-Tab>`       | indent / dedent the selection                 |
| `S`                       | search                                        |
| `gd` / `<C-t>`            | go to definition / back                       |
| `grn`                     | rename                                        |
| `]d` / `[d`               | next / previous diagnostic                    |
| `<leader>tb`              | toggle the blame, remembered across sessions  |
| `K`                       | the definition under the cursor, in a popup   |
| `<C-space>`               | completion menu, or its docs, in insert mode  |

menus open on the bottom line, `esc esc` or `<C-c>` closes them\
`K` ([vis-peek](https://github.com/w0x7y/vis-peek)) shows a function's source or the line that creates a variable, with the comment above it; `K` again, `<Escape>` or moving closes it. the status line shows the cursor line's problem, and hover is `:lspc-hover`

![<leader>ff finding config files](screenshots/find.png)

![the completion menu after typing co: matched letters lit and each kind in its color](screenshots/complete.png)

`<leader>ff` ([vis-fzf-open](https://codefloe.com/mcepl/vis-fzf-open), fd's files in fzf), and the completion menu ([vis-cmp](https://github.com/w0x7y/vis-cmp)) as you type: names only (`K` shows the rest), `<Tab>`/`<S-Tab>` pick, `<Enter>` accepts what you picked (a new line otherwise), `<C-y>` accepts the first, `<C-e>` closes

### what's in it

~ [rime](https://github.com/w0x7y/rime)'s vis port, in whichever variant `~/.local/state/rime/variant` says at startup\
~ tree-sitter syntax highlighting ([vis-ts-highlight](https://github.com/w0x7y/vis-ts-highlight)) layered with lsp semantic tokens ([vis-semantic-tokens](https://github.com/w0x7y/vis-semantic-tokens)), matching neovim's rime roles except parameters (peach) and macros (lime), which get colors of their own\
~ relative line numbers, the cursor line shows its own\
~ the terminal's cursor changes shape with the mode, like neovim: a block in normal mode, a bar in insert mode, an underline in visual, replace and operator-pending mode\
~ [vis-diredit](https://github.com/w0x7y/vis-diredit), oil.nvim style: `<leader>e` opens the file's folder as a buffer, again for the folder above it. dot folders come first, then folders, dot files and files. rename a line to rename the file, `dd` to delete it, add a line to create one (end it in `/` for a folder), and `:w` lists the changes on the bottom line and asks before doing them. `<Enter>` opens an entry\
~ smart indent while typing ([vis-smartindent](https://github.com/w0x7y/vis-smartindent)): `<Enter>` adds a level after a line ending in an open bracket, `do`, `then`, `else` or (python, yaml) `:`, and splits `{|}` over three lines. a closing bracket, `end`, `else`, `fi` or `done` dedents its line to the block's opener\
~ format on save through [vis-format](https://github.com/milhnl/vis-format) with stylua, clang-format, ruff, rustfmt, csharpier, prettier, zig fmt and revo fmt, all at 2 spaces, and goimports (or gofmt) for Go, which indents with tabs\
~ diagnostics underline the problem in its color: red error, yellow warning, blue info, cyan hint, and each line's worst problem follows the line as a pill tinted in that color. both show in normal mode only, like the blame\
~ indent guides ([vis-indent-guides](https://github.com/w0x7y/vis-indent-guides)): a `│` at each indent level, in rime's whitespace color\
~ git signs against the index, updated as you type: added lines are green, changed lines blue, and the line above removed lines red. shown on the `number`, as a `bar` in the gap before the text, as the `background` behind the number, or as a `sign`: a colored cell and a cell of the theme's `bg_alt` before the number, like gitsigns.nvim on a shaded sign column (removed lines get an underline instead, like its `▁`). a vis built with [vis-gitsigns' `text_pos.patch`](https://github.com/w0x7y/vis-gitsigns/blob/main/patches/text_pos.patch) draws its `┃` and `▁` instead of the solid cell and the underline, and shows the cursor line's last commit after it (`author, 5 days ago - summary`), like gitsigns.nvim's blame. picked in `visrc.lua` or with `:set gitsigns`: this config uses the `sign`, which widens the number column by two cells through `numberwidth`. the bar and background are the color faded into the theme's background by `opacity`, from 0 to 1: 0.1 here, set in `visrc.lua`, and 0.35 if unset. the index is read on open and save, so a `git add` from a shell shows after the next save\
~ vis-lspc, vis-modal, vis-autoclose, vis-colorizer, vis-format and vis-fzf-open, copied into `plugins/`, their fixes marked `Local patch`. [vis-ts-highlight](https://github.com/w0x7y/vis-ts-highlight), [vis-semantic-tokens](https://github.com/w0x7y/vis-semantic-tokens), [vis-gitsigns](https://github.com/w0x7y/vis-gitsigns), [vis-cursorshape](https://github.com/w0x7y/vis-cursorshape), [vis-diredit](https://github.com/w0x7y/vis-diredit), [vis-smartindent](https://github.com/w0x7y/vis-smartindent), [vis-indent-guides](https://github.com/w0x7y/vis-indent-guides), [vis-cmp](https://github.com/w0x7y/vis-cmp) and [vis-peek](https://github.com/w0x7y/vis-peek) are our own (all collected in [vis-plugins-w0x7y](https://github.com/w0x7y/vis-plugins-w0x7y)) and work standalone on any vis config

![the same c++ with vis's lpeg lexer, with vis-ts-highlight, and with vis-semantic-tokens on top](screenshots/highlighting.png)

what each layer adds: tree-sitter colors types, fields and parameter declarations, and clangd's semantic tokens mark macros, every use of a parameter and enum members

the status line: mode, file, the cursor line's problem, the file's totals and line:col, each a rounded pill on the editor's background, the mode in blue

```text
 NORMAL  open.lua  warning: Undefined global `nme`.          W1 H4  9:3
```

![rime-frost, with vis-colorizer showing its palette in color, indent guides and the cursor line's blame](screenshots/rime-frost.png)

rime-frost, with vis-colorizer showing its palette in color

### layout

```text
visrc.lua               options, plugins and keys
config/lsp.lua          language servers and lsp keys
config/format.lua       format on save: vis-format's formatters
config/diagnostics.lua  diagnostics on the status line and after their line
csharpier.json          csharpier's 2 space indent
themes/                 rime's five variants, generated by its tools/build.py
lexers/revo.lua         revo highlighting
plugins/                vis-ts-highlight, vis-semantic-tokens, vis-lspc, vis-modal,
                        vis-autoclose, vis-colorizer, vis-format, vis-fzf-open,
                        vis-cmp, vis-peek, style-compat.lua
tests/                  live editor regression tests
screenshots/            the pictures in this README
```

### tests

the tests need the patched vis build above, python 3, lua-language-server and stylua. from the dotfiles repo, run

```sh
python3 vis/tests/test_config.py "${XDG_CONFIG_HOME:-$HOME/.config}/vis" --managed
```

the test starts vis in a temporary terminal with its own state and plugin cache. it checks startup, the theme, git signs and blame, a real lua diagnostic, editing keys, format on save and the directory buffer. pass an older config directory and omit `--managed` to check the same behavior before the migration.
