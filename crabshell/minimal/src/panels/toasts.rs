//! Minimal notification toasts (7C): compact flush top-right stack directly
//! beneath the top bar. Auto-archiving toasts show a 2px top fuse plus `*`
//! (`HOLD` on hover); sticky/critical toasts show `PIN` with no fuse.

use std::time::Duration;

use crabshell::prelude::*;

use crate::components::{label, surface, text_style, tui_button};
use crate::services::{Services, notifs::focus_app};
use crate::theme::{self, Theme};
use crate::ui::{Panel, Ui};

const WIDTH: f32 = 320.0;
const DEFAULT_TTL_MS: u32 = 6000;
const TICK_MS: u64 = 50;

fn ttl_for(urgency: Urgency, timeout: Timeout) -> Option<u32> {
  if urgency == Urgency::Critical {
    return None;
  }
  match timeout {
    Timeout::Never => None,
    Timeout::After(d) => Some(d.as_millis().clamp(250, 120_000) as u32),
    _ => Some(DEFAULT_TTL_MS),
  }
}

fn popup_ttl_ms(n: &Notification) -> Option<u32> {
  ttl_for(n.urgency, n.timeout)
}

pub fn toasts(cx: &Cx, output: &Output) -> PanelWindow {
  let (t, ui, notifs) = (Theme::get(cx), Ui::get(cx), Services::get(cx).notifs);
  let popups = notifs.popups;
  PanelWindow::new(output)
    .visible(move || !popups.with(Vec::is_empty) && !ui.is_open(Panel::Notifs) && !ui.is_open(Panel::Cc))
    .anchors(Edge::Top | Edge::Right)
    .layer(Layer::Overlay)
    .exclusive_zone(-1)
    .namespace("minimal-toast")
    .margins(Margins::new(theme::BAR_ZONE - 1, 0, 0, 0))
    .width(WIDTH as u32)
    .fit_content(true)
    .mask_content(true)
    .child(
      Column::new().gap(6).children_keyed(
        move || popups.get(),
        |n: &Notification| n.id,
        move |cx, n| toast(cx, t, n),
      ),
    )
}

fn toast(cx: &Cx, t: Theme, n: Memo<Notification>) -> Button {
  let id = n.get_untracked().id;
  let notifs = cx.notifications();
  let critical = cx.memo(move || n.with(|n| n.urgency == Urgency::Critical));
  let ttl_ms = cx.memo(move || n.with(popup_ttl_ms));
  let hovered = cx.signal(false);
  let remaining = cx.signal(1.0_f32);
  let p = move || t.pal.get();

  let held = notifs.clone();
  let mut was_hovered = false;
  cx.effect(move || {
    let on = hovered.get();
    if on {
      remaining.set(1.0);
    } else if was_hovered {
      held.restart_popup(id);
      remaining.set(1.0);
    }
    was_hovered = on;
    held.hold_popup(id, on);
  });

  // Drain the top fuse toward `[*]` while this toast is auto-archiving.
  cx.interval(Duration::from_millis(TICK_MS), move || {
    if hovered.get_untracked() {
      return;
    }
    if let Some(ms) = ttl_ms.get_untracked() {
      let step = TICK_MS as f32 / ms as f32;
      remaining.update(|r| *r = (*r - step).max(0.0));
    }
  });

  let fuse = Row::new()
    .visible(move || ttl_ms.with(Option::is_some))
    .style(Style::new().width(WIDTH).height(2.0).shrink(0.0))
    .child(Row::new().style(move || {
      let w = (WIDTH * remaining.get().clamp(0.0, 1.0)).round();
      Style::new()
        .width(w)
        .height(2.0)
        .shrink(0.0)
        .background(if hovered.get() { p().comment } else { p().blue })
    }));

  let dismiss = notifs.clone();
  let header = Row::new()
    .align(Align::Center)
    .justify(Justify::SpaceBetween)
    .child(label(
      move || {
        let app = n.with(|n| {
          if n.app_name.is_empty() {
            "notify".to_owned()
          } else {
            n.app_name.clone()
          }
        });
        if critical.get() { format!("! {app}") } else { app }
      },
      move || text_style(t, theme::FONT_SMALL, if critical.get() { p().red } else { p().blue }),
    ))
    .child(
      Row::new()
        .gap(8)
        .align(Align::Center)
        .child(label(
          move || {
            if ttl_ms.with(Option::is_none) {
              String::from("PIN")
            } else if hovered.get() {
              String::from("HOLD")
            } else {
              String::from("*")
            }
          },
          move || {
            let c = if critical.get() { p().red } else { p().comment };
            text_style(t, theme::FONT_TINY, c)
          },
        ))
        .child(
          tui_button(cx, t, "[x]", move |_| p().comment)
            .on_click(move |_| dismiss.dismiss(id)),
        ),
    );

  let summary = Text::new(move || n.get().summary)
    .max_lines(2)
    .elide(Elide::End)
    .visible(move || n.with(|n| !n.summary.is_empty()))
    .style(move || {
      text_style(t, theme::FONT_SIZE, p().fg_bright).font(theme::font(theme::FONT_SIZE).weight(theme::DEMI_BOLD))
    });

  let body = Text::new(move || n.with(|n| n.body.split_whitespace().collect::<Vec<_>>().join(" ")))
    .max_lines(3)
    .elide(Elide::End)
    .visible(move || n.with(|n| !n.body.trim().is_empty()))
    .style(move || text_style(t, theme::FONT_SMALL, p().muted));

  let notifs2 = notifs.clone();
  let actions = Row::new()
    .wrap(true)
    .gap(6)
    .style(Style::new().padding_top(4))
    .visible(move || n.with(|n| n.actions.iter().any(|(k, _)| k != "default")))
    .children_keyed(
      move || {
        n.get()
          .actions
          .into_iter()
          .filter(|(k, _)| k != "default")
          .take(3)
          .collect::<Vec<_>>()
      },
      |(k, _): &(String, String)| k.clone(),
      move |cx, action| {
        let notifs = notifs2.clone();
        tui_button(
          cx,
          t,
          move || {
            let (k, text) = action.get();
            format!("[{}]", if text.is_empty() { k } else { text })
          },
          move |_| p().fg,
        )
        .on_click(move |_| {
          notifs.invoke(id, &action.get_untracked().0);
          notifs.hide_popup(id);
        })
      },
    );

  let click = notifs.clone();
  Button::new(
    Column::new()
      .style(move || {
        let mut st = surface(t, true, false).clip(true).width(WIDTH);
        if critical.get() {
          st = st.border(1.0, p().red);
        }
        st
      })
      .child(fuse)
      .child(
        Column::new()
          .gap(3)
          .style(Style::new().padding(8, 12))
          .child(header)
          .child(summary)
          .child(body)
          .child(actions),
      ),
  )
  .hovered(hovered)
  .cursor(CursorShape::Pointer)
  .on_click(move |cx| {
    let notif = n.get_untracked();
    if notif.actions.iter().any(|(k, _)| k == "default") {
      click.invoke(id, "default");
      focus_app(cx, &notif);
      click.hide_popup(id);
    } else if focus_app(cx, &notif) {
      click.hide_popup(id);
    } else {
      click.dismiss(id);
    }
  })
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn computes_auto_archive_ttl() {
    assert_eq!(ttl_for(Urgency::Normal, Timeout::Default), Some(6000));
    assert_eq!(ttl_for(Urgency::Normal, Timeout::After(Duration::from_secs(3))), Some(3000));
    assert_eq!(ttl_for(Urgency::Normal, Timeout::Never), None);
    assert_eq!(ttl_for(Urgency::Critical, Timeout::Default), None);
  }
}
