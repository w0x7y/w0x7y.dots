# fish, w0x7y special

my [fish](https://fishshell.com) config. [rime](https://github.com/w0x7y/rime) colors, a minimal `~ $` prompt and only the aliases i actually use

### install

needs eza for `ls` and `lt`, bat for man pages and ripgrep for `rgrep`. fastfetch, tty-clock, pipes.sh and sl are optional, for the functions named after them. `functions/fastfetch.fish` reads its configs from `~/.config/fastfetch/`, which isn't in this repo. made on fish `4.9`

link from the repo root (keeps `~/.config/fish/fish_variables` local):

```sh
just link
```

or copy standalone:

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cp -r w0x7y.dots/fish ~/.config/
```

this replaces your `config.fish` and defines a custom `fish_prompt`

### aliases

| alias | runs |
| --- | --- |
| `ls` | eza with hidden files, folders first, no icons |
| `lt` | the same, as a tree |
| `gs` | `git status` |
| `gd` | `git diff` |
| `ga` | `git add` |
| `gc` | `git commit -m` |
| `gb` | `git branch -a` |
| `grep`, `egrep` | colored matches |
| `rgrep` | ripgrep with rime colors. plain `rg` is untouched |
| `h` | `eval "$(horse)"` |
| `dots` | `dots-layout` (layout switcher) |
| `clock` | tty-clock in rime blue |
| `pipes` | pipes.sh with rounded pipes |
| `sl` | sl, small and interruptible with ctrl+c |

### what's in it

~ rime colors from `themes/rime.theme`, rime's fish port\
~ quiet startup (`set -g fish_greeting`), no banner on new terminals. `fastfetch` stays available as a wrapper function when run by hand\
~ minimal `~ $` prompt (`prompt_pwd` plus `$`, or `#` for root). the suffix switches to `$fish_color_status` after a non-zero exit\
~ `EDITOR` is vis and `BROWSER` is librewolf\
~ `~/.local/bin`, `~/.cargo/bin`, `~/go/bin`, `~/.dotnet/tools` and the android sdk go on `PATH`. fish skips the ones that don't exist\
~ man pages in color through bat\
~ [autopair.fish](https://github.com/jorgebucaran/autopair.fish) 1.0.4, unedited, closes brackets and quotes as you type. typing the closing one steps over it, and backspace in an empty pair deletes both

### layout

```text
config.fish       settings, prompt and aliases
themes/rime.theme rime's fish colors
conf.d/           autopair's key bindings
functions/        autopair's functions, plus fastfetch, clock, pipes and sl
autopair.LICENSE  autopair's license
```

_license: [mit](../LICENSE), except autopair, which keeps [its own](autopair.LICENSE)_
