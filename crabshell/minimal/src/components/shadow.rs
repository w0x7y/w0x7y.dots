//! Shadows disabled in minimal layout (kept as a no-op stub for panel callers).

use crabshell::prelude::*;

use crate::theme::Theme;

#[allow(dead_code)]
#[derive(Clone, Copy)]
pub struct ShadowLook {
  pub radius: f32,
  pub blur: f32,
  pub offset_y: f32,
  pub dark_alpha: f32,
  pub light_alpha: f32,
}

#[allow(dead_code)]
pub fn panel_shadow(
  _t: Theme,
  _rect: impl Fn() -> Option<Rect> + 'static,
  _look: ShadowLook,
  _alpha: impl Fn() -> f32 + 'static,
) -> Row {
  Row::new().visible(false)
}
