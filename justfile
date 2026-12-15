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

# Swap a single app (hyprland, crabshell, kitty, tmux, vis, nvim, vesktop, librewolf)
swap app name:
  @"{{layout}}" swap "{{app}}" "{{name}}"

# Pick a layout interactively with fzf
pick:
  @"{{layout}}" pick
