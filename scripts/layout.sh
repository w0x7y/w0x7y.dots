#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH="$(readlink -f "$0")"
DOTS="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dots-layout"
CRABSHELL="$(command -v crabshell 2>/dev/null || printf '%s/.cargo/bin/crabshell' "$HOME")"
APPS=(hyprland sway crabshell kitty tmux vis nvim vesktop librewolf)
STATIC_APPS=(fish ghostty crabshell-greeter)

is_sway() {
  [ -n "${SWAYSOCK:-}" ] || { [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -d "$CFG/sway" ]; }
}

list_app() {
  local f d
  case "$1" in
    hyprland)  for f in "$DOTS/hyprland/layouts"/*.lua; do [ -f "$f" ] && basename "$f" .lua; done ;;
    sway)      for f in "$DOTS/sway/layouts"/*.conf; do [ -f "$f" ] && basename "$f" .conf; done ;;
    crabshell) for d in "$DOTS/crabshell"/*/; do [ -f "${d}Cargo.toml" ] && basename "$d"; done ;;
    kitty)     for f in "$DOTS/kitty/layouts"/*.conf; do [ -f "$f" ] && basename "$f" .conf; done ;;
    tmux)      for f in "$DOTS/tmux/layouts"/*.conf; do [ -f "$f" ] && basename "$f" .conf; done ;;
    vis)       for f in "$DOTS/vis/layouts"/*.lua; do [ -f "$f" ] && basename "$f" .lua; done ;;
    nvim)      for f in "$DOTS/nvim/lua/layouts"/*.lua; do [ -f "$f" ] && basename "$f" .lua; done ;;
    vesktop)   for f in "$DOTS/vesktop/layouts"/*.css; do [ -f "$f" ] && basename "$f" .css; done ;;
    librewolf) for f in "$DOTS/librewolf/layouts"/*.css; do [ -f "$f" ] && basename "$f" .css; done ;;
    *) echo "Error: unknown app '$1' (supported: ${APPS[*]})" >&2; exit 1 ;;
  esac
}

has_layout() {
  local app="$1" name="$2"
  case "$app" in
    hyprland)  [ -f "$DOTS/hyprland/layouts/$name.lua" ] ;;
    sway)      [ -f "$DOTS/sway/layouts/$name.conf" ] ;;
    crabshell) [ -f "$DOTS/crabshell/$name/Cargo.toml" ] ;;
    kitty)     [ -f "$DOTS/kitty/layouts/$name.conf" ] ;;
    tmux)      [ -f "$DOTS/tmux/layouts/$name.conf" ] ;;
    vis)       [ -f "$DOTS/vis/layouts/$name.lua" ] ;;
    nvim)      [ -f "$DOTS/nvim/lua/layouts/$name.lua" ] ;;
    vesktop)   [ -f "$DOTS/vesktop/layouts/$name.css" ] ;;
    librewolf) [ -f "$DOTS/librewolf/layouts/$name.css" ] ;;
    *) return 1 ;;
  esac
}

list_profiles() {
  local app
  for app in "${APPS[@]}"; do
    list_app "$app"
  done | sort -u
}

link_entry() {
  local src="$1" dst="$2"
  mkdir -p "$(dirname "$dst")"
  [ -d "$dst" ] && [ ! -L "$dst" ] && rm -rf "$dst"
  ln -sfn "$src" "$dst"
}

write_vesktop_css() {
  local name="$1" out="$CFG/vesktop/settings/quickCss.css" tmp
  mkdir -p "$(dirname "$out")"
  tmp="$out.tmp.$$"
  cat "$DOTS/vesktop/quickCss.css" > "$tmp"
  printf '\n' >> "$tmp"
  cat "$DOTS/vesktop/layouts/$name.css" >> "$tmp"
  mv -f "$tmp" "$out"
  mkdir -p "$STATE"
  printf '%s\n' "$name" > "$STATE/vesktop"
}

librewolf_profile_dir() {
  local root rel
  for root in "$CFG/librewolf/librewolf" "$HOME/.librewolf"; do
    [ -f "$root/profiles.ini" ] || continue
    rel="$(awk -F= '/^Default=/{print $2; exit}' "$root/profiles.ini")"
    [ -n "$rel" ] && [ -d "$root/$rel" ] && { printf '%s/%s' "$root" "$rel"; return 0; }
    rel="$(awk -F= '/^Path=/{print $2; exit}' "$root/profiles.ini")"
    [ -n "$rel" ] && [ -d "$root/$rel" ] && { printf '%s/%s' "$root" "$rel"; return 0; }
  done
  return 1
}

write_librewolf_css() {
  local name="$1" prof out tmp
  if ! prof="$(librewolf_profile_dir)"; then
    echo "Error: LibreWolf profile directory not found" >&2
    exit 1
  fi
  out="$prof/chrome/userChrome.css"
  mkdir -p "$(dirname "$out")"
  tmp="$out.tmp.$$"
  cat "$DOTS/librewolf/userChrome.css" > "$tmp"
  printf '\n' >> "$tmp"
  cat "$DOTS/librewolf/layouts/$name.css" >> "$tmp"
  mv -f "$tmp" "$out"
  mkdir -p "$STATE"
  printf '%s\n' "$name" > "$STATE/librewolf"
}

link_app() {
  local app="$1" item
  case "$app" in
    hyprland)
      local cfg_dir="$CFG/hypr" saved_colors="" saved_wall=""
      if [ -L "$cfg_dir" ]; then
        [ -L "$cfg_dir/rime-colors.lua" ] && saved_colors="$(readlink "$cfg_dir/rime-colors.lua")"
        [ -L "$cfg_dir/wallpaper" ] && saved_wall="$(readlink "$cfg_dir/wallpaper")"
        rm "$cfg_dir"
      fi
      mkdir -p "$cfg_dir"
      for item in hyprland.lua xdph.conf rime-colors-rime.lua rime-colors-rime-frost.lua config layouts scripts; do
        [ -e "$DOTS/hyprland/$item" ] && link_entry "$DOTS/hyprland/$item" "$cfg_dir/$item"
      done
      if [ -n "$saved_colors" ]; then
        ln -sfn "$saved_colors" "$cfg_dir/rime-colors.lua"
      elif [ ! -e "$cfg_dir/rime-colors.lua" ]; then
        ln -sfn "rime-colors-rime.lua" "$cfg_dir/rime-colors.lua"
      fi
      [ -n "$saved_wall" ] && ln -sfn "$saved_wall" "$cfg_dir/wallpaper"
      [ -e "$cfg_dir/layout.lua" ] || ln -sfn "layouts/rime.lua" "$cfg_dir/layout.lua"
      ;;
    sway)
      mkdir -p "$CFG/sway"
      [ -e "$DOTS/sway/layouts" ] && link_entry "$DOTS/sway/layouts" "$CFG/sway/layouts"
      [ -e "$CFG/sway/layout.conf" ] || ln -sfn "layouts/rime.conf" "$CFG/sway/layout.conf"
      ;;
    crabshell)
      if [ ! -f "$STATE/crabshell" ] && [ -f "$DOTS/crabshell/rime/Cargo.toml" ]; then
        mkdir -p "$STATE"
        printf 'rime\n' > "$STATE/crabshell"
      fi
      ;;
    kitty)
      mkdir -p "$CFG/kitty"
      for item in kitty.conf dark-theme.auto.conf light-theme.auto.conf no-preference-theme.auto.conf layouts; do
        [ -e "$DOTS/kitty/$item" ] && link_entry "$DOTS/kitty/$item" "$CFG/kitty/$item"
      done
      [ -e "$CFG/kitty/layout.conf" ] || ln -sfn "layouts/rime.conf" "$CFG/kitty/layout.conf"
      ;;
    tmux)
      mkdir -p "$CFG/tmux"
      for item in tmux.conf colors-rime.conf colors-rime-frost.conf rime.conf rime-frost.conf layouts; do
        [ -e "$DOTS/tmux/$item" ] && link_entry "$DOTS/tmux/$item" "$CFG/tmux/$item"
      done
      [ -e "$CFG/tmux/colors.conf" ] || ln -sfn "colors-rime.conf" "$CFG/tmux/colors.conf"
      [ -e "$CFG/tmux/layout.conf" ] || ln -sfn "layouts/rime.conf" "$CFG/tmux/layout.conf"
      ;;
    vis)
      mkdir -p "$CFG/vis/plugins/vis-ts-highlight"
      for item in visrc.lua csharpier.json config themes lexers layouts; do
        [ -e "$DOTS/vis/$item" ] && link_entry "$DOTS/vis/$item" "$CFG/vis/$item"
      done
      for item in "$DOTS/vis/plugins"/*; do
        [ -e "$item" ] || continue
        local base
        base="$(basename "$item")"
        if [ "$base" = "vis-ts-highlight" ]; then
          # Keep compiled ts.so local to ~/.config/vis instead of inside the repo
          local f
          for f in init.lua Makefile ts.c; do
            [ -e "$item/$f" ] && link_entry "$item/$f" "$CFG/vis/plugins/vis-ts-highlight/$f"
          done
        else
          link_entry "$item" "$CFG/vis/plugins/$base"
        fi
      done
      [ -e "$CFG/vis/layout.lua" ] || ln -sfn "layouts/rime.lua" "$CFG/vis/layout.lua"
      ;;
    nvim)
      mkdir -p "$CFG/nvim/lua"
      for item in init.lua csharpier.json ftplugin snippets lazy-lock.json; do
        [ -e "$DOTS/nvim/$item" ] && link_entry "$DOTS/nvim/$item" "$CFG/nvim/$item"
      done
      for item in config plugins layouts; do
        [ -e "$DOTS/nvim/lua/$item" ] && link_entry "$DOTS/nvim/lua/$item" "$CFG/nvim/lua/$item"
      done
      [ -e "$CFG/nvim/lua/layout.lua" ] || ln -sfn "layouts/rime.lua" "$CFG/nvim/lua/layout.lua"
      ;;
    vesktop)
      if [ ! -f "$STATE/vesktop" ] && [ -d "$CFG/vesktop/settings" ]; then
        write_vesktop_css rime
      fi
      ;;
    librewolf)
      if [ ! -f "$STATE/librewolf" ] && librewolf_profile_dir >/dev/null 2>&1; then
        write_librewolf_css rime
      fi
      ;;
  esac
}

link_static() {
  local app="$1" item
  case "$app" in
    fish)
      # Keep fish_variables local instead of symlinking the whole ~/.config/fish dir
      mkdir -p "$CFG/fish"
      for item in config.fish themes conf.d functions autopair.LICENSE; do
        [ -e "$DOTS/fish/$item" ] && link_entry "$DOTS/fish/$item" "$CFG/fish/$item"
      done
      ;;
    ghostty)
      mkdir -p "$CFG/ghostty"
      for item in config.ghostty themes shaders; do
        [ -e "$DOTS/ghostty/$item" ] && link_entry "$DOTS/ghostty/$item" "$CFG/ghostty/$item"
      done
      ;;
    crabshell-greeter)
      if [ -d "$CFG/crabshell-greeter" ] && [ ! -L "$CFG/crabshell-greeter" ]; then
        local backup
        backup="$(mktemp -d "$CFG/crabshell-greeter.backup.XXXXXX")"
        mv -T "$CFG/crabshell-greeter" "$backup"
        echo "Saved local greeter in $backup"
      fi
      ln -sfn "$DOTS/crabshell-greeter" "$CFG/crabshell-greeter"
      sync_greeter "$(cat "$STATE/crabshell")"
      ;;
  esac
}

cmd_link() {
  local app
  for app in "${APPS[@]}"; do
    if [ "$app" = "hyprland" ] && is_sway; then continue; fi
    if [ "$app" = "sway" ] && ! is_sway; then continue; fi
    link_app "$app"
    echo "Linked $app"
  done
  for app in "${STATIC_APPS[@]}"; do
    link_static "$app"
    echo "Linked $app"
  done
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$SCRIPT_PATH" "$HOME/.local/bin/dots-layout"
  echo "Linked dots-layout -> $HOME/.local/bin/dots-layout"
}

sync_greeter() {
  local dir=/var/cache/rime-greeter tmp
  if [ -d "$dir" ] && tmp="$(mktemp "$dir/.layout.XXXXXX")"; then
    if printf '%s\n' "$1" > "$tmp" && chmod 644 "$tmp" && mv -fT "$tmp" "$dir/layout"; then
      return 0
    fi
    rm -f "$tmp"
  fi
  echo "Warning: cannot update $dir/layout. Run just install-greeter to set up greetd." >&2
}

cmd_swap() {
  local app="${1:-}" name="${2:-}" sock
  if [ -z "$app" ] || [ -z "$name" ]; then
    echo "Usage: $(basename "$0") swap <app> <name>" >&2
    exit 2
  fi

  # Validate app name before checking layouts
  list_app "$app" >/dev/null
  if ! has_layout "$app" "$name"; then
    echo "Error: $app layout '$name' not found (available: $(list_app "$app" | tr '\n' ' '))" >&2
    exit 1
  fi

  case "$app" in
    hyprland)
      [ -e "$CFG/hypr/layouts" ] || link_app hyprland
      ln -sfn "layouts/$name.lua" "$CFG/hypr/layout.lua"
      hyprctl reload >/dev/null 2>&1 || true
      ;;
    sway)
      [ -e "$CFG/sway/layouts" ] || link_app sway
      ln -sfn "layouts/$name.conf" "$CFG/sway/layout.conf"
      swaymsg -q reload >/dev/null 2>&1 || true
      ;;
    crabshell)
      if [ ! -x "$CRABSHELL" ]; then
        echo "Error: crabshell binary not found at $CRABSHELL" >&2
        exit 1
      fi
      "$CRABSHELL" use "$DOTS/crabshell/$name"
      mkdir -p "$STATE"
      printf '%s\n' "$name" > "$STATE/crabshell"
      sync_greeter "$name"
      ;;
    kitty)
      [ -e "$CFG/kitty/layouts" ] || link_app kitty
      ln -sfn "layouts/$name.conf" "$CFG/kitty/layout.conf"
      pkill -USR1 -x kitty 2>/dev/null || true
      ;;
    tmux)
      [ -e "$CFG/tmux/layouts" ] || link_app tmux
      ln -sfn "layouts/$name.conf" "$CFG/tmux/layout.conf"
      for sock in "${TMUX_TMPDIR:-/tmp}/tmux-$(id -u)"/*; do
        if [ -S "$sock" ]; then
          [ -e "$CFG/tmux/colors.conf" ] && tmux -S "$sock" source-file "$CFG/tmux/colors.conf" 2>/dev/null || true
          tmux -S "$sock" source-file "$CFG/tmux/layout.conf" 2>/dev/null || true
        fi
      done
      ;;
    vis)
      [ -e "$CFG/vis/layouts" ] || link_app vis
      ln -sfn "layouts/$name.lua" "$CFG/vis/layout.lua"
      ;;
    nvim)
      [ -e "$CFG/nvim/lua/layouts" ] || link_app nvim
      ln -sfn "layouts/$name.lua" "$CFG/nvim/lua/layout.lua"
      for sock in "${XDG_RUNTIME_DIR:-/tmp}"/nvim.*; do
        [ -S "$sock" ] && timeout 2 nvim --server "$sock" --remote-expr "v:lua.dots_reload_layout()" >/dev/null 2>&1 || true
      done
      ;;
    vesktop)
      write_vesktop_css "$name"
      ;;
    librewolf)
      write_librewolf_css "$name"
      ;;
  esac
  echo "Swapped $app -> $name"
}

cmd_use() {
  local name="${1:-}" app matched=0
  if [ -z "$name" ]; then
    echo "Usage: $(basename "$0") use <name>" >&2
    exit 2
  fi

  for app in "${APPS[@]}"; do
    if [ "$app" = "hyprland" ] && is_sway; then continue; fi
    if [ "$app" = "sway" ] && ! is_sway; then continue; fi
    if [ "$app" = "vesktop" ] && [ ! -d "$CFG/vesktop/settings" ]; then continue; fi
    if has_layout "$app" "$name"; then
      cmd_swap "$app" "$name"
      matched=1
    fi
  done

  if [ "$matched" -eq 0 ]; then
    echo "Error: no app defines layout '$name' (available: $(list_profiles | tr '\n' ' '))" >&2
    exit 1
  fi
}

active_layout() {
  case "$1" in
    hyprland)  [ -L "$CFG/hypr/layout.lua" ] && basename "$(readlink "$CFG/hypr/layout.lua")" .lua || echo "(not linked)" ;;
    sway)      [ -L "$CFG/sway/layout.conf" ] && basename "$(readlink "$CFG/sway/layout.conf")" .conf || echo "(not linked)" ;;
    crabshell) [ -f "$STATE/crabshell" ] && cat "$STATE/crabshell" || echo "(unknown)" ;;
    kitty)     [ -L "$CFG/kitty/layout.conf" ] && basename "$(readlink "$CFG/kitty/layout.conf")" .conf || echo "(not linked)" ;;
    tmux)      [ -L "$CFG/tmux/layout.conf" ] && basename "$(readlink "$CFG/tmux/layout.conf")" .conf || echo "(not linked)" ;;
    vis)       [ -L "$CFG/vis/layout.lua" ] && basename "$(readlink "$CFG/vis/layout.lua")" .lua || echo "(not linked)" ;;
    nvim)      [ -L "$CFG/nvim/lua/layout.lua" ] && basename "$(readlink "$CFG/nvim/lua/layout.lua")" .lua || echo "(not linked)" ;;
    vesktop)   [ -f "$STATE/vesktop" ] && cat "$STATE/vesktop" || echo "(not linked)" ;;
    librewolf) [ -f "$STATE/librewolf" ] && cat "$STATE/librewolf" || echo "(not linked)" ;;
  esac
}

cmd_status() {
  local app avail
  for app in "${APPS[@]}"; do
    avail="$(list_app "$app" | paste -sd ',' - | sed 's/,/, /g')"
    printf '%-10s %-12s [%s]\n' "$app" "$(active_layout "$app")" "$avail"
  done
  printf '%-10s %-12s [rime, minimal]\n' greeter "$(cat /var/cache/rime-greeter/layout 2>/dev/null || echo '(unknown)')"
}

cmd_pick() {
  if ! command -v fzf >/dev/null 2>&1; then
    echo "Error: fzf is required for pick" >&2
    exit 1
  fi

  local choice kind name
  choice="$({
    local p app l
    for p in $(list_profiles); do printf 'all        %s\n' "$p"; done
    for app in "${APPS[@]}"; do
      for l in $(list_app "$app"); do printf '%-10s %s\n' "$app" "$l"; done
    done
  } | fzf --prompt='layout> ' --height=40% --reverse)" || exit 0

  read -r kind name <<<"$choice"
  if [ "$kind" = "all" ]; then
    cmd_use "$name"
  else
    cmd_swap "$kind" "$name"
  fi
}

case "${1:-status}" in
  link)   cmd_link ;;
  swap)   cmd_swap "${2:-}" "${3:-}" ;;
  use)    cmd_use "${2:-}" ;;
  status) cmd_status ;;
  pick)   cmd_pick ;;
  -h|--help|help)
    cat <<EOF
Usage: $(basename "$0") <command>
  link                 Link managed configs and ~/.local/bin/dots-layout
  status               Show active layouts across all apps
  use <name>           Swap every app that defines <name>
  swap <app> <name>    Swap a single app (${APPS[*]})
  pick                 Pick interactively with fzf
EOF
    ;;
  *)
    echo "Unknown command: $1 (try --help)" >&2
    exit 2
    ;;
esac
