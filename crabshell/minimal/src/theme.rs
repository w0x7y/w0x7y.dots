//! Minimal 0% round Rime / Rime Frost palette, metrics, and zero-motion theme.
//! Follows ~/.local/state/rime/variant (written by ~/.config/hypr/scripts/theme.sh)
//! so dark/light switching recolors the shell live.

use crabshell::prelude::*;

/// ~/.local/state/rime, where theme.sh keeps its state.
pub fn state_dir() -> std::path::PathBuf {
  home().join(".local/state/rime")
}

pub fn home() -> std::path::PathBuf {
  std::env::var_os("HOME").map(Into::into).unwrap_or_default()
}

/// Every color the shell uses, flat and fully opaque.
#[derive(Clone, Copy, PartialEq, Debug)]
pub struct Palette {
  pub dark: bool,
  pub solid: bool,
  // base16
  pub base: Color,
  pub mantle: Color,
  pub surface: Color,
  pub overlay: Color,
  pub line: Color,
  pub comment: Color,
  pub muted: Color,
  pub fg: Color,
  pub fg_bright: Color,
  pub bright: Color,
  pub red: Color,
  pub pink: Color,
  pub yellow: Color,
  pub green: Color,
  pub cyan: Color,
  pub blue: Color,
  pub violet: Color,
  pub slate: Color,
  // opaque flat surfaces
  pub glass: Color,
  pub glass_strong: Color,
  pub highlight: Color,
  pub card: Color,
  pub card2: Color,
  pub track: Color,
  pub accent_soft: Color,
  pub on_accent: Color,
  pub scrim: Color,
}

const fn rgba(r: u8, g: u8, b: u8, a: f32) -> Color {
  Color::rgb(r, g, b).with_alpha(a)
}

impl Palette {
  pub fn new(dark: bool, _solid: bool) -> Palette {
    let pick = |d: &str, l: &str| if dark { Color::hex(d) } else { Color::hex(l) };
    let base = pick("#23272e", "#eef1f5");
    let mantle = pick("#1d2026", "#f7f8fa");
    let surface = pick("#2b3038", "#e3e7ee");
    let overlay = pick("#3a404b", "#d2d8e2");
    let line = pick("#333842", "#dbe0e8");
    let blue = pick("#7aa4e4", "#2e62c0");
    Palette {
      dark,
      solid: true,
      base,
      mantle,
      surface,
      overlay,
      line,
      comment: pick("#6b768c", "#7f899b"),
      muted: pick("#9aa4b6", "#566073"),
      fg: pick("#c3ccd9", "#363d4a"),
      fg_bright: pick("#dce2eb", "#272d37"),
      bright: pick("#f0f3f8", "#181c23"),
      red: pick("#d98a9c", "#b83d63"),
      pink: pick("#e8a8cc", "#a34396"),
      yellow: pick("#e4d098", "#866405"),
      green: pick("#9ad8ac", "#267b4f"),
      cyan: pick("#7cc4d0", "#0f7480"),
      blue,
      violet: pick("#bb98d6", "#7650c4"),
      slate: pick("#7987a1", "#5f7090"),
      glass: mantle,
      glass_strong: base,
      highlight: line,
      card: surface,
      card2: overlay,
      track: overlay,
      accent_soft: pick("#2c384b", "#d7e2f4"),
      on_accent: mantle,
      scrim: if dark {
        rgba(10, 12, 15, 0.45)
      } else {
        rgba(24, 28, 35, 0.18)
      },
    }
  }
}

// ---- type ----
pub const FONT: &str = "IosevkaTerm Nerd Font Mono";
pub const FONT_SIZE: f32 = 16.0; // bar and body
pub const FONT_SMALL: f32 = 14.0; // meta
pub const FONT_TINY: f32 = 13.0;
pub const DEMI_BOLD: u16 = 600;

pub const fn font(size: f32) -> Font {
  Font::new(FONT, size)
}

// ---- metrics (0% round, flush top bar) ----
pub const ISLAND_HEIGHT: u32 = 36;
pub const BAR_ZONE: i32 = ISLAND_HEIGHT as i32;

/// The theme every part of the shell reads: a Copy handle, provided once.
#[derive(Clone, Copy)]
pub struct Theme {
  pub pal: Memo<Palette>,
}

impl Theme {
  pub fn provide(cx: &Cx) -> Theme {
    let variant = cx.file_view(state_dir().join("variant")).text();
    let dark = cx.memo(move || variant.with(|v| v.as_deref().map(str::trim) != Some("rime-frost")));
    let pal = cx.memo(move || Palette::new(dark.get(), true));
    let theme = Theme { pal };
    cx.provide(theme);
    theme
  }

  pub fn get(cx: &Cx) -> Theme {
    *cx.service::<Theme>().expect("the root closure provides the theme")
  }

  /// Animations are off in minimal: everything snaps instantly.
  pub fn bouncy(self) -> Transition {
    Transition::new(0)
  }
  pub fn snap(self) -> Transition {
    Transition::new(0)
  }
  pub fn exit(self) -> Transition {
    Transition::new(0)
  }
  pub fn canim(self) -> Transition {
    Transition::new(0)
  }
  pub fn ease(self, _ms: u32) -> Transition {
    Transition::new(0)
  }
}
