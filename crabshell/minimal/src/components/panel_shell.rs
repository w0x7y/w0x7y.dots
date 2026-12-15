//! Minimal panel shell: flat 0% round opaque surface, zero animations,
//! supporting flush bottom-bar docking (full-width or corner) and centered
//! wide command palettes.

use std::collections::BTreeMap;
use std::rc::Rc;

use crabshell::prelude::*;

use super::{screen_size, surface};
use crate::theme::{self, Theme};
use crate::ui::{Panel, Ui};

#[derive(Clone, Copy)]
pub struct Panels {
  pub glass: Signal<BTreeMap<Panel, (Rect, f32)>>,
}

impl Panels {
  pub fn new(cx: &Cx) -> Panels {
    Panels {
      glass: cx.signal(BTreeMap::new()),
    }
  }
}

#[allow(dead_code)]
#[derive(Clone, Copy)]
pub struct Shell {
  pub shown: Memo<bool>,
  pub opened: ReadSignal<u32>,
  pub moving: ReadSignal<bool>,
  pub surface: ReadSignal<bool>,
}

pub struct PanelShell {
  pub name: Panel,
  pub width: u32,
  pub pad: u32,
  /// Stretch edge-to-edge horizontally (used by the wide bottom dashboard).
  pub full_width: bool,
  /// Anchored to Left or Right edge with margin (0 = flush to screen edge).
  pub side: Option<(Edge, i32)>,
  /// Anchored to the bottom edge (flush against the bottom bar).
  pub from_bottom: bool,
  /// Centered vertically on the output (for command palettes).
  pub center_y: bool,
  pub grab_keyboard: bool,
  pub margin_top: i32,
  /// Bottom margin when `from_bottom` is true. Defaults to `BAR_ZONE - 1` so
  /// the panel's 1px bottom border shares the bottom bar's 1px top hairline.
  pub margin_bottom: i32,
  pub max_height: Option<Memo<f32>>,
  pub on_key: Option<Rc<dyn Fn(&Cx, &KeyEvent) -> bool>>,
}

impl PanelShell {
  pub fn new(name: Panel, width: u32) -> PanelShell {
    PanelShell {
      name,
      width,
      pad: 0,
      full_width: false,
      side: None,
      from_bottom: false,
      center_y: false,
      grab_keyboard: false,
      margin_top: theme::BAR_ZONE - 1,
      margin_bottom: 0,
      max_height: None,
      on_key: None,
    }
  }

  pub fn build<W: Widget>(
    self,
    cx: &Cx,
    output: &Output,
    panels: Panels,
    body: impl Fn(&Cx, Shell) -> W + 'static,
  ) -> Shell {
    let (t, ui) = (Theme::get(cx), Ui::get(cx));
    let PanelShell {
      name,
      width,
      pad,
      full_width,
      side,
      from_bottom,
      center_y,
      grab_keyboard,
      margin_top,
      margin_bottom,
      max_height,
      on_key,
    } = self;
    let pad = pad as f32;
    let shown = cx.memo(move || ui.open.get() == name);
    let opened = cx.signal(0_u32);
    cx.effect(move || {
      if shown.get() {
        opened.update(|n| *n += 1);
      }
    });
    let moving = cx.signal(false);
    let body_rect = cx.signal(Rect::new(0.0, 0.0, 0.0, 0.0));
    let screen = screen_size(cx, output);
    let panel_w = move || {
      if full_width {
        screen.get().0
      } else {
        width as f32
      }
    };
    let full_h = move || (body_rect.get().height + pad * 2.0).max(1.0);
    let surface_h = move || match max_height {
      Some(cap) => cap.get().ceil().max(full_h().ceil()),
      None => full_h().ceil(),
    };

    cx.effect(move || {
      let (sw, sh) = screen.get();
      let pw = panel_w();
      let ph = if shown.get() { full_h() } else { 0.0 };
      let x = if full_width {
        0.0
      } else {
        match side {
          Some((Edge::Left, m)) => m as f32,
          Some((_, m)) => sw - m as f32 - pw,
          None => ((sw - pw) / 2.0).round(),
        }
      };
      let y = if center_y {
        ((sh - surface_h()) / 2.0).round()
      } else if from_bottom {
        sh - margin_bottom as f32 - ph
      } else {
        margin_top as f32
      };
      let rect = Rect::new(x, y, pw, ph);
      let p = if shown.get() { 1.0 } else { 0.0 };
      panels.glass.update(|all| {
        all.insert(name, (rect, p));
      });
    });

    let on_screen = cx.signal(false);
    let shell = Shell {
      shown,
      opened: opened.read_only(),
      moving: moving.read_only(),
      surface: on_screen.read_only(),
    };
    let body = Rc::new(body);
    let output = output.clone();
    cx.lazy_window(
      move || shown.get(),
      move |cx| {
        let output = &output;
        let on_key = on_key.clone();
        let content = Column::new()
          .geometry(body_rect)
          .style(move || Style::new().width(panel_w() - pad * 2.0).shrink(0.0))
          .child(body(cx, shell));

        let mut anchors = if center_y {
          Anchors::default()
        } else {
          Anchors::from(if from_bottom { Edge::Bottom } else { Edge::Top })
        };
        if full_width {
          anchors = anchors | Edge::Left | Edge::Right;
        } else if let Some((edge, _)) = side {
          anchors = anchors | edge;
        }

        PanelWindow::new(output)
          .anchors(anchors)
          .margins(move || {
            let (left, right) = if full_width {
              (0, 0)
            } else {
              match side {
                Some((Edge::Left, m)) => (m, 0),
                Some((_, m)) => (0, m),
                None => (0, 0),
              }
            };
            if center_y {
              Margins::new(0, right, 0, left)
            } else {
              Margins::new(margin_top, right, margin_bottom, left)
            }
          })
          .width(move || panel_w() as u32)
          .height(move || surface_h() as u32)
          .exclusive_zone(-1)
          .layer(Layer::Overlay)
          .namespace("minimal-panel")
          .shown(on_screen)
          .keyboard_focus(move || match (shown.get(), grab_keyboard) {
            (false, _) => KeyboardFocus::None,
            (true, true) => KeyboardFocus::Exclusive,
            (true, false) => KeyboardFocus::OnDemand,
          })
          .mask_content(true)
          .on_key(move |cx, event| {
            if on_key.as_ref().is_some_and(|f| f(cx, event)) {
              return true;
            }
            if event.key == Key::Escape {
              ui.close();
              return true;
            }
            false
          })
          .child(
            Column::new()
              .justify(if from_bottom && !center_y {
                Justify::End
              } else {
                Justify::Start
              })
              .child(
                Column::new()
                  .style(move || {
                    surface(t, true, false)
                      .radius(0.0)
                      .clip(true)
                      .padding(pad as u32, pad as u32)
                      .width(panel_w())
                  })
                  .child(content),
              ),
          )
      },
    );
    shell
  }
}
