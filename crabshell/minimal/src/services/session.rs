use crabshell::prelude::*;

use crate::theme::home;

/// True when running under Sway rather than Hyprland.
pub fn is_sway() -> bool {
  std::env::var_os("SWAYSOCK").is_some_and(|v| !v.is_empty())
    && std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_none_or(|v| v.is_empty())
}

pub fn scripts() -> std::path::PathBuf {
  home().join(if is_sway() {
    ".config/sway/scripts"
  } else {
    ".config/hypr/scripts"
  })
}

pub fn logout(cx: &Cx) {
  if is_sway() {
    cx.sway().dispatch("exit");
  } else {
    cx.hyprland().exit();
  }
}

pub fn reboot(cx: &Cx) {
  cx.logind().reboot();
}

pub fn poweroff(cx: &Cx) {
  cx.logind().power_off();
}

pub fn screenshot(cx: &Cx, region: bool) {
  let mut command = std::process::Command::new(scripts().join("screenshot.sh"));
  if region {
    command.arg("region");
  }
  cx.exec_detached(command);
}

/// Toggles dark/light theme via theme.sh; the walls service picks the matching wallpaper.
pub fn toggle_theme(cx: &Cx) {
  let mut command = std::process::Command::new(scripts().join("theme.sh"));
  command.arg("toggle");
  cx.exec_detached(command);
}
