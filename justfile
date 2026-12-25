root := justfile_directory()
layout := root / "scripts" / "layout.sh"

# Show available commands
default:
  @just --list

# Link configs for all managed apps and ~/.local/bin/dots-layout
link:
  @"{{layout}}" link

# Show active layouts across all apps
status:
  @"{{layout}}" status

# Swap every app that defines <name>
use name:
  @"{{layout}}" use "{{name}}"

# Swap a single app (hyprland, sway, crabshell, kitty, tmux, vis, nvim, vesktop, librewolf)
swap app name:
  @"{{layout}}" swap "{{app}}" "{{name}}"

# Pick a layout interactively with fzf
pick:
  @"{{layout}}" pick

# Build and install the greetd login screen for this compositor
install-greeter compositor="auto":
  #!/usr/bin/env bash
  set -eu
  cd "{{root}}/crabshell-greeter"
  compositor="{{compositor}}"
  if [ "$compositor" = auto ]; then
    if [ -n "${SWAYSOCK:-}" ] || [ ! -x /usr/bin/start-hyprland ]; then
      compositor=sway
    else
      compositor=hyprland
    fi
  fi
  CARGO_TARGET_DIR="$HOME/.cache/crabshell-greeter/target" cargo build --release --locked
  sudo ./install.sh "$compositor"
