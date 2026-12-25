//! Laptop power profile management via `cx.system_info()` and `cx.power_profiles()`.
//! Only connects to `power-profiles-daemon` on laptops, and runs `power-mode.sh`
//! when present to sync desktop effects, refresh rate, brightness cap, and terminal opacity.

use std::cell::Cell;

use crabshell::prelude::*;

use crate::services::session;
use crate::theme::state_dir;

#[derive(Clone, Copy)]
pub struct Power {
  pub available: Memo<bool>,
  pub active: Memo<Option<PowerProfile>>,
  pub profiles: Memo<Vec<PowerProfile>>,
}

/// Orders available profiles consistently: Battery Saver, Balanced, Performance.
pub fn ordered_profiles(raw: &[PowerProfile]) -> Vec<PowerProfile> {
  [
    PowerProfile::PowerSaver,
    PowerProfile::Balanced,
    PowerProfile::Performance,
  ]
  .into_iter()
  .filter(|p| raw.contains(p))
  .collect()
}

/// Maps a power profile to the `power-mode.sh` argument (`saver` or `full`).
pub fn mode_for(profile: PowerProfile) -> &'static str {
  match profile {
    PowerProfile::PowerSaver => "saver",
    _ => "full",
  }
}

/// Short label for Rime's Control Center widget.
pub fn label_for(profile: PowerProfile) -> &'static str {
  match profile {
    PowerProfile::PowerSaver => "Saver",
    PowerProfile::Balanced => "Balanced",
    PowerProfile::Performance => "Perf",
    _ => "Auto",
  }
}

/// Material Design glyph for each power profile.
pub fn glyph_for(profile: PowerProfile) -> u32 {
  match profile {
    PowerProfile::PowerSaver => 0xF032A,  // md-leaf
    PowerProfile::Balanced => 0xF056D,    // md-scale_balance
    PowerProfile::Performance => 0xF0241, // md-flash
    _ => 0xF056D,
  }
}

impl Power {
  pub fn new(cx: &Cx) -> Power {
    let info = cx.system_info();
    let is_laptop = cx.memo(move || info.with(|i| i.is_laptop));
    let active_sig: Signal<Option<ReadSignal<Option<PowerProfile>>>> = cx.signal(None);
    let avail_sig: Signal<Option<ReadSignal<Vec<PowerProfile>>>> = cx.signal(None);
    let shell = cx.clone();
    cx.effect(move || {
      if is_laptop.get() && active_sig.with_untracked(Option::is_none) {
        let pp = shell.power_profiles();
        active_sig.set(Some(pp.active()));
        avail_sig.set(Some(pp.available()));
      }
    });

    let profiles = cx.memo(move || {
      avail_sig
        .get()
        .map_or_else(Vec::new, |sig| sig.with(|all| ordered_profiles(all)))
    });
    let available = cx.memo(move || is_laptop.get() && !profiles.with(Vec::is_empty));
    let active = cx.memo(move || active_sig.get().and_then(|sig| sig.get()));

    // Keep power-mode.sh in sync when the active profile changes (from CC, udev, or CLI),
    // and once at startup if ~/.local/state/rime/power disagrees with the active profile.
    let root = cx.clone();
    let last_profile = Cell::new(None::<PowerProfile>);
    cx.effect(move || {
      let Some(profile) = active.get() else {
        return;
      };
      let prev = last_profile.replace(Some(profile));
      if prev == Some(profile) {
        return;
      }
      let mode = mode_for(profile);
      if prev.is_none() {
        let saved = std::fs::read_to_string(state_dir().join("power")).unwrap_or_default();
        if saved.trim() == mode {
          return;
        }
      }
      let script = session::scripts().join("power-mode.sh");
      if script.is_file() {
        let mut cmd = std::process::Command::new(script);
        cmd.arg(mode);
        root.exec_detached(cmd);
      }
    });

    Power {
      available,
      active,
      profiles,
    }
  }

  pub fn set(self, cx: &Cx, profile: PowerProfile) {
    cx.power_profiles().set(profile);
  }
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn orders_available_profiles_and_maps_modes() {
    let raw = vec![
      PowerProfile::Performance,
      PowerProfile::Balanced,
      PowerProfile::PowerSaver,
    ];
    assert_eq!(
      ordered_profiles(&raw),
      vec![
        PowerProfile::PowerSaver,
        PowerProfile::Balanced,
        PowerProfile::Performance,
      ]
    );
    assert_eq!(
      ordered_profiles(&[PowerProfile::Balanced, PowerProfile::PowerSaver]),
      vec![PowerProfile::PowerSaver, PowerProfile::Balanced]
    );
    assert_eq!(mode_for(PowerProfile::PowerSaver), "saver");
    assert_eq!(mode_for(PowerProfile::Balanced), "full");
    assert_eq!(mode_for(PowerProfile::Performance), "full");
  }
}
