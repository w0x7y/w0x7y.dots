//! Active keyboard layout (US / HE), from Sway or Hyprland.

use std::cell::Cell;
use std::rc::Rc;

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

fn parse_json_string(json: &str, start: usize) -> Option<(String, usize)> {
  let mut out = String::new();
  let mut chars = json[start + 1..].char_indices();
  while let Some((idx, ch)) = chars.next() {
    match ch {
      '"' => return Some((out, start + 1 + idx + 1)),
      '\\' => match chars.next()?.1 {
        '"' => out.push('"'),
        '\\' => out.push('\\'),
        '/' => out.push('/'),
        'n' => out.push('\n'),
        'r' => out.push('\r'),
        't' => out.push('\t'),
        other => out.push(other),
      },
      other => out.push(other),
    }
  }
  None
}

pub(crate) fn json_str(json: &str, key: &str) -> Option<String> {
  let bytes = json.as_bytes();
  let mut i = 0;
  while i < bytes.len() {
    if bytes[i] != b'"' {
      i += 1;
      continue;
    }
    let (token, next) = parse_json_string(json, i)?;
    i = next;
    let mut j = i;
    while j < bytes.len() && bytes[j].is_ascii_whitespace() {
      j += 1;
    }
    if bytes.get(j) != Some(&b':') || token != key {
      continue;
    }
    j += 1;
    while j < bytes.len() && bytes[j].is_ascii_whitespace() {
      j += 1;
    }
    if bytes.get(j) == Some(&b'"') {
      return parse_json_string(json, j).map(|(val, _)| val);
    }
  }
  None
}

fn json_u32(json: &str, key: &str) -> Option<u32> {
  let bytes = json.as_bytes();
  let mut i = 0;
  while i < bytes.len() {
    if bytes[i] != b'"' {
      i += 1;
      continue;
    }
    let (token, next) = parse_json_string(json, i)?;
    i = next;
    let mut j = i;
    while j < bytes.len() && bytes[j].is_ascii_whitespace() {
      j += 1;
    }
    if bytes.get(j) != Some(&b':') || token != key {
      continue;
    }
    j += 1;
    while j < bytes.len() && bytes[j].is_ascii_whitespace() {
      j += 1;
    }
    let start = j;
    while j < bytes.len() && bytes[j].is_ascii_digit() {
      j += 1;
    }
    if j > start {
      return json[start..j].parse().ok();
    }
  }
  None
}

fn event_layout(json: &str) -> Option<String> {
  let change = json_str(json, "change")?;
  if !matches!(change.as_str(), "xkb_layout" | "xkb_keymap" | "added") {
    return None;
  }
  json_str(json, "xkb_active_layout_name")
}

fn initial_layout(json: &str) -> Option<String> {
  let bytes = json.as_bytes();
  let mut i = 0;
  let mut depth = 0_usize;
  let mut obj_start = None;
  let mut fallback = None;
  while i < bytes.len() {
    match bytes[i] {
      b'"' => {
        let (_, next) = parse_json_string(json, i)?;
        i = next;
        continue;
      }
      b'{' => {
        if depth == 0 {
          obj_start = Some(i);
        }
        depth += 1;
      }
      b'}' if depth > 0 => {
        depth -= 1;
        if depth == 0
          && let Some(start) = obj_start.take()
        {
          let obj = &json[start..=i];
          if let Some(name) = json_str(obj, "xkb_active_layout_name") {
            if json_u32(obj, "xkb_active_layout_index").unwrap_or(0) > 0 {
              return Some(name);
            }
            if fallback.is_none() {
              fallback = Some(name);
            }
          }
        }
      }
      _ => {}
    }
    i += 1;
  }
  fallback
}

impl Kbd {
  pub fn new(cx: &Cx) -> Kbd {
    if session::is_sway() {
      let current = cx.signal(String::from("English (US)"));
      let seen_event = Rc::new(Cell::new(false));
      let seen = Rc::clone(&seen_event);
      cx.sway().on_event(&[SwayEventKind::Input], move |ev| {
        if let Some(name) = event_layout(&ev.data) {
          seen.set(true);
          current.set(name);
        }
      });
      let init = cx.process(|| ["swaymsg", "-t", "get_inputs", "-r"]);
      let status = init.exit_status();
      let stdout = init.stdout();
      let seen = Rc::clone(&seen_event);
      cx.effect(move || {
        if status.get().is_some()
          && !seen.get()
          && let Some(name) = stdout.with_untracked(|out| initial_layout(out))
        {
          current.set(name);
        }
      });
      Kbd {
        layout: cx.memo(move || current.with(|name| label(name))),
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
