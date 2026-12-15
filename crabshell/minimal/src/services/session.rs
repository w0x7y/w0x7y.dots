use crabshell::prelude::*;

use crate::theme::home;

pub fn scripts() -> std::path::PathBuf {
  home().join(".config/hypr/scripts")
}

pub fn logout(cx: &Cx) {
  cx.hyprland().exit();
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
