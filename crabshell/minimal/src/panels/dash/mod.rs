//! Minimal system panel: centered flush beneath the top bar, showing only
//! CPU, RAM, and temperature meters with no uptime or extra sections.

mod system;

use crabshell::prelude::*;

use crate::components::{PanelShell, Panels};
use crate::ui::Panel;

const WIDTH: u32 = 440;

pub fn dashboard(cx: &Cx, output: &Output, panels: Panels) {
  let shell = PanelShell {
    full_width: false,
    from_bottom: false,
    pad: 0,
    ..PanelShell::new(Panel::Dash, WIDTH)
  };
  shell.build(cx, output, panels, move |cx, _shell| {
    system::section(cx, WIDTH as f32)
  });
}
