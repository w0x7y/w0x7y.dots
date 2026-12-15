use crabshell::prelude::*;

use crate::theme::home;
use crate::ui::Ui;

pub fn scripts() -> std::path::PathBuf {
  home().join(".config/hypr/scripts")
}

pub fn logout(cx: &Cx) {
  cx.hyprland().exit();
}

/// Locks immediately and suspends via logind; panels/lock.rs also listens to
/// `preparing_for_sleep` and holds sleep off with `delay_sleep_until` until
/// the lock surface is shown.
pub fn suspend(cx: &Cx) {
  Ui::get(cx).lock();
  cx.logind().suspend();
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
