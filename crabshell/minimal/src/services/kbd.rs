//! Active keyboard layout (US / HE), from Sway or Hyprland.

use crabshell::prelude::*;

use crate::services::session;

#[derive(Clone, Copy)]
pub struct Kbd {
  pub layout: Memo<String>,
}

fn label(name: &str) -> String {
  match name {
    "Hebrew" => "HE".into(),
    "English (US)" => "US".into(),
    "" => "??".into(),
    name => name.chars().take(2).collect::<String>().to_uppercase(),
  }
}

impl Kbd {
  pub fn new(cx: &Cx) -> Kbd {
    if session::is_sway() {
      let layouts = cx.sway().keyboard_layouts();
      Kbd {
        layout: cx.memo(move || {
          layouts.with(|l| {
            let current = l.as_ref().and_then(|l| l.names.get(l.current_idx as usize));
            current.map_or_else(|| "US".into(), |name| label(name))
          })
        }),
      }
    } else {
      let layouts = cx.hyprland().keyboard_layouts();
      Kbd {
        layout: cx.memo(move || layouts.with(|l| l.as_ref().map_or_else(|| "US".into(), |l| label(&l.current_name)))),
      }
    }
  }

  pub fn next(self, cx: &Cx) {
    if session::is_sway() {
      cx.sway().dispatch("input type:keyboard xkb_switch_layout next");
    } else {
      cx.hyprland().next_keyboard_layout();
    }
  }
}
