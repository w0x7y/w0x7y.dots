# tmux, w0x7y special

my tmux config. [rime](https://github.com/w0x7y/rime) colors, swappable top-bar layouts (`rime` and `minimal`) and alt keys that skip the prefix

![tmux with rime: nvim and a shell side by side, three windows and the clock on the top bar](screenshots/tmux.png)

nvim beside a shell. the blue window on the bar is the current one

### install

needs tmux `3.3`+, and a nerd font for the `rime` layout's pill caps and zoom icon

recommended via the repo switcher (links `~/.config/tmux/` and enables live layout swaps):

```sh
just link
```

or copy standalone:

```sh
git clone https://github.com/w0x7y/w0x7y.dots
cp -r w0x7y.dots/tmux ~/.config/
ln -sfn layouts/rime.conf ~/.config/tmux/layout.conf
tmux
```

tmux finds `~/.config/tmux/tmux.conf` on its own, and `prefix r` reloads it

### keys

alt keys work without the prefix. the prefix is tmux's default, `C-b`

| key | does |
| --- | --- |
| `alt+arrows` | move to the pane in that direction |
| `alt+\` | split side by side |
| `alt+-` | split top and bottom |
| `alt+n` | new window |
| `alt+z` | zoom the pane (`󰊓` in `rime`, `[Z]` in `minimal`) |
| `alt+x` | close the pane, without asking |
| `alt+1` to `alt+9` | go to that window |
| `prefix r` | reload the config |

splits and new windows from alt keys open in the current pane's directory\
the mouse is off, so `prefix [` scrolls back. copy mode uses vi keys

### layouts

`tmux.conf` sources `~/.config/tmux/layout.conf` at the end. swap live across every running tmux server with `dots-layout swap tmux <rime|minimal>`:

~ `rime`: rounded pill tabs, `󰊓` zoom icon, rounded popup and menu borders\
~ `minimal`: one continuous flush squared top bar, `[Z]` text zoom marker, single-line popup and menu borders

### what's in it

~ the bar sits on top, with windows on the left floating on the terminal and the date and time on the right. no session name\
~ the current window turns blue, the rest stay gray, and a window that rings the bell turns pink\
~ windows and panes count from 1, and windows renumber when one closes\
~ 50000 lines of scrollback. messages stay up for 2 seconds\
~ programs inside can set the system clipboard through tmux with OSC 52\
~ kitty's image protocol passes through, for `kitten icat` and yazi previews\
~ focus events reach programs inside, so nvim knows when you switch away and back\
~ extended keys in kitty. snacks.nvim then asks tmux for the terminal's name instead of asking kitty, whose reply would leak into nvim as keystrokes\
~ rime or rime-frost: `colors.conf` links to `colors-rime.conf` or `colors-rime-frost.conf`, which load rime's stock port and then the bar's colors. the theme script flips the link and reloads every running tmux\
~ `rime.conf` and `rime-frost.conf` are rime's tmux ports, unedited, so newer ones drop right in

### layout

```text
tmux.conf               options, keys, shared bar settings, sources layout.conf
layouts/rime.conf       rounded pills, nerd font zoom icon, rounded borders
layouts/minimal.conf    continuous flush top bar, [Z] zoom marker, single borders
colors.conf             a link to the variant in use
colors-rime.conf        rime: its port, then the bar's colors
colors-rime-frost.conf  rime-frost: its port, then the bar's colors
rime.conf               rime's tmux colors, unedited
rime-frost.conf         rime-frost's tmux colors, unedited
screenshots/            the picture in this README
```

_license: [mit](../LICENSE)_
