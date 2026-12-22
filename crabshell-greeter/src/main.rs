//! Rime / Minimal greetd greeter built with Crabshell.
//! Reads `/var/cache/rime-greeter/layout` (`rime` or `minimal`) and
//! `/var/cache/rime-greeter/variant` (`rime` or `rime-frost`), discovers
//! installed sessions from `/usr/share/{wayland-sessions,xsessions}`, and
//! exposes a session switcher in the bottom-left corner opposite the power
//! controls.

use std::path::{Path, PathBuf};
use std::rc::Rc;

use crabshell::prelude::*;
use crabshell::serde_json::{self, Value};

const DEFAULT_SESSION_CMD: &[&str] = &["uwsm", "start", "-e", "-D", "Hyprland", "hyprland.desktop"];
const START_SWAY: &str = "/usr/local/bin/start-sway";
const CACHE_DIR: &str = "/var/cache/rime-greeter";
const RIME_FONT: &str = "Maple Mono NF";
const MINIMAL_FONT: &str = "IosevkaTerm Nerd Font Mono";
const DEMI_BOLD: u16 = 600;
const MIN_INPUT_W: f32 = 190.0;
const MIN_INPUT_H: f32 = 34.0;

const PANEL_CURVE: Easing = Easing::Spline(&[
    [0.0105, 0.0255, 0.0211, 0.0455, 0.0316, 0.0686],
    [0.0509, 0.1107, 0.0701, 0.154, 0.0894, 0.223],
    [0.1144, 0.3124, 0.1393, 0.4435, 0.1643, 0.5394],
    [0.1939, 0.653, 0.2234, 0.7591, 0.253, 0.8348],
    [0.2865, 0.9205, 0.3201, 0.9762, 0.3536, 1.0083],
    [0.3907, 1.0438, 0.4277, 1.0549, 0.4648, 1.0543],
    [0.5051, 1.0537, 0.5454, 1.0442, 0.5857, 1.0358],
    [0.629, 1.0268, 0.6722, 1.0163, 0.7155, 1.01],
    [0.7616, 1.0031, 0.8077, 0.9998, 0.8538, 0.9982],
    [0.9025, 0.9964, 0.9513, 0.9982, 1.0, 1.0],
]);

const BOUNCY_CURVE: Easing = Easing::Spline(&[
    [0.0059, 0.0231, 0.0119, 0.0413, 0.0178, 0.0614],
    [0.0318, 0.109, 0.0458, 0.1573, 0.0598, 0.2296],
    [0.0804, 0.3358, 0.101, 0.5255, 0.1216, 0.6604],
    [0.1481, 0.834, 0.1747, 0.9859, 0.2012, 1.0686],
    [0.2332, 1.1683, 0.2653, 1.19, 0.2973, 1.172],
    [0.3345, 1.1512, 0.3718, 1.0938, 0.409, 1.049],
    [0.4512, 0.9981, 0.4935, 0.9728, 0.5357, 0.969],
    [0.5827, 0.9647, 0.6297, 0.9791, 0.6767, 0.9895],
    [0.7283, 1.0008, 0.78, 1.0059, 0.8316, 1.0058],
    [0.8877, 1.0056, 0.9439, 1.0022, 1.0, 1.0],
]);

const SNAP_CURVE: Easing = Easing::Spline(&[
    [0.0167, 0.0315, 0.0667, 0.1061, 0.1, 0.1891],
    [0.1333, 0.2722, 0.1667, 0.4055, 0.2, 0.4981],
    [0.2333, 0.5907, 0.2667, 0.6784, 0.3, 0.7447],
    [0.3333, 0.811, 0.3667, 0.858, 0.4, 0.896],
    [0.4333, 0.9339, 0.4667, 0.9544, 0.5, 0.9722],
    [0.5333, 0.9901, 0.5667, 0.9965, 0.6, 1.003],
    [0.6333, 1.0094, 0.6667, 1.0098, 0.7, 1.0109],
    [0.7333, 1.012, 0.7667, 1.0105, 0.8, 1.0098],
    [0.8333, 1.009, 0.8667, 1.008, 0.9, 1.0064],
    [0.9333, 1.0047, 0.9833, 1.0011, 1.0, 1.0],
]);

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum LayoutMode {
    Rime,
    Minimal,
}

impl LayoutMode {
    fn parse(raw: &str) -> LayoutMode {
        if raw.trim().eq_ignore_ascii_case("minimal") {
            LayoutMode::Minimal
        } else {
            LayoutMode::Rime
        }
    }

    fn load() -> LayoutMode {
        let raw =
            std::fs::read_to_string(PathBuf::from(CACHE_DIR).join("layout")).unwrap_or_default();
        Self::parse(&raw)
    }
}

#[derive(Clone, PartialEq, Eq, Debug)]
struct SessionEntry {
    id: String,
    name: String,
    cmd: Vec<String>,
    env: Vec<String>,
}

fn split_exec(raw: &str) -> Vec<String> {
    let mut args = Vec::new();
    let mut cur = String::new();
    let mut quote: Option<char> = None;
    let mut chars = raw.chars().peekable();
    while let Some(c) = chars.next() {
        match quote {
            Some(q) if c == q => quote = None,
            Some('"') if c == '\\' => {
                if let Some(next) = chars.next() {
                    cur.push(next);
                }
            }
            Some(_) => cur.push(c),
            None if c == '"' || c == '\'' => quote = Some(c),
            None if c == '\\' => {
                if let Some(next) = chars.next() {
                    cur.push(next);
                }
            }
            None if c.is_whitespace() => {
                if !cur.is_empty() {
                    args.push(std::mem::take(&mut cur));
                }
            }
            None => cur.push(c),
        }
    }
    if !cur.is_empty() {
        args.push(cur);
    }
    // Strip freedesktop field codes (%u, %U, %f, %F, etc.).
    args.into_iter()
        .filter(|a| !(a.len() == 2 && a.starts_with('%')))
        .collect()
}

fn parse_desktop_session(path: &Path, content: &str, kind: &str) -> Option<SessionEntry> {
    let mut in_entry = false;
    let mut name = String::new();
    let mut exec = String::new();
    let mut desktop_names = String::new();
    let mut hidden = false;

    for raw in content.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if line.starts_with('[') && line.ends_with(']') {
            in_entry = line == "[Desktop Entry]";
            continue;
        }
        if !in_entry {
            continue;
        }
        let Some((k, v)) = line.split_once('=') else {
            continue;
        };
        match k.trim() {
            "Name" if name.is_empty() => name = v.trim().to_owned(),
            "Exec" => exec = v.trim().to_owned(),
            "DesktopNames" => desktop_names = v.trim().to_owned(),
            "Hidden" | "NoDisplay" if v.trim().eq_ignore_ascii_case("true") => hidden = true,
            _ => {}
        }
    }

    if hidden || name.is_empty() || exec.is_empty() {
        return None;
    }
    let cmd = split_exec(&exec);
    if cmd.is_empty() {
        return None;
    }
    let stem = path
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or(&name)
        .to_owned();
    let is_uwsm = cmd.first().is_some_and(|c| c == "uwsm" || c.ends_with("/uwsm"));
    let mut env = Vec::new();
    if !is_uwsm {
        env.push(format!("XDG_SESSION_TYPE={kind}"));
        if !desktop_names.is_empty() {
            let clean = desktop_names.trim_end_matches(';').replace(';', ":");
            if !clean.is_empty() {
                env.push(format!("XDG_CURRENT_DESKTOP={clean}"));
            }
        }
    }
    Some(SessionEntry {
        id: format!("{kind}:{stem}"),
        name,
        cmd,
        env,
    })
}

fn discover_sessions() -> Vec<SessionEntry> {
    let mut out = Vec::new();
    for (dir, kind) in [
        ("/usr/share/wayland-sessions", "wayland"),
        ("/usr/share/xsessions", "x11"),
    ] {
        let Ok(entries) = std::fs::read_dir(dir) else {
            continue;
        };
        for entry in entries.filter_map(Result::ok) {
            let path = entry.path();
            if path.extension().and_then(|e| e.to_str()) != Some("desktop") {
                continue;
            }
            if let Ok(content) = std::fs::read_to_string(&path)
                && let Some(session) = parse_desktop_session(&path, &content, kind)
            {
                out.push(session);
            }
        }
    }
    let sway = on_sway();
    if out.is_empty() && sway {
        out.push(SessionEntry {
            id: String::from("wayland:sway"),
            name: String::from("Sway"),
            cmd: vec![String::from("/usr/bin/sway")],
            env: vec![String::from("XDG_SESSION_TYPE=wayland"), String::from("XDG_CURRENT_DESKTOP=sway")],
        });
    } else if out.is_empty() {
        out.push(SessionEntry {
            id: String::from("wayland:hyprland-uwsm"),
            name: String::from("Hyprland (uwsm-managed)"),
            cmd: DEFAULT_SESSION_CMD.iter().map(|s| (*s).to_owned()).collect(),
            env: Vec::new(),
        });
    }
    // Without systemd, plain sway gets no session bus or PipeWire; the wrapper starts both.
    if Path::new(START_SWAY).is_file() {
        for s in out.iter_mut().filter(|s| s.id == "wayland:sway") {
            s.cmd = vec![START_SWAY.to_owned()];
        }
    }
    out.sort_by(|a, b| {
        let rank = |s: &SessionEntry| {
            let id = s.id.to_ascii_lowercase();
            if (sway && id == "wayland:sway") || (!sway && id.contains("hyprland-uwsm")) {
                0
            } else if id.contains("hyprland") {
                1
            } else {
                2
            }
        };
        rank(a)
            .cmp(&rank(b))
            .then_with(|| a.name.to_lowercase().cmp(&b.name.to_lowercase()))
    });
    out
}

fn load_saved_session_index(sessions: &[SessionEntry]) -> usize {
    let saved = std::fs::read_to_string(PathBuf::from(CACHE_DIR).join("session"))
        .ok()
        .map(|s| s.trim().to_owned())
        .unwrap_or_default();
    if !saved.is_empty()
        && let Some(idx) = sessions.iter().position(|s| s.id == saved)
    {
        return idx;
    }
    0
}

fn save_session_id(id: &str) {
    let path = PathBuf::from(CACHE_DIR).join("session");
    let _ = std::fs::write(path, format!("{id}\n"));
}

#[derive(Clone, Copy)]
struct Palette {
    dark: bool,
    base: Color,
    mantle: Color,
    surface: Color,
    line: Color,
    fg: Color,
    fg_bright: Color,
    muted: Color,
    comment: Color,
    blue: Color,
    green: Color,
    red: Color,
    glass_strong: Color,
    highlight: Color,
    card2: Color,
    accent_soft: Color,
}

impl Palette {
    fn load() -> Palette {
        let variant =
            std::fs::read_to_string(PathBuf::from(CACHE_DIR).join("variant")).unwrap_or_default();
        Self::from_dark(variant.trim() != "rime-frost")
    }

    fn from_dark(dark: bool) -> Palette {
        let pick = |d: &str, l: &str| if dark { Color::hex(d) } else { Color::hex(l) };
        let blue = pick("#7aa4e4", "#2e62c0");
        Palette {
            dark,
            base: pick("#23272e", "#eef1f5"),
            mantle: pick("#1d2026", "#f7f8fa"),
            surface: pick("#2b3038", "#e3e7ee"),
            line: pick("#333842", "#dbe0e8"),
            fg: pick("#c3ccd9", "#363d4a"),
            fg_bright: pick("#dce2eb", "#272d37"),
            muted: pick("#9aa4b6", "#566073"),
            comment: pick("#6b768c", "#7f899b"),
            blue,
            green: pick("#9ad8ac", "#267b4f"),
            red: pick("#d98a9c", "#b83d63"),
            glass_strong: if dark {
                Color::rgb(35, 39, 46).with_alpha(0.80)
            } else {
                Color::rgb(242, 244, 247).with_alpha(0.84)
            },
            highlight: if dark {
                Color::rgb(220, 226, 235).with_alpha(0.08)
            } else {
                Color::rgb(255, 255, 255).with_alpha(0.72)
            },
            card2: if dark {
                Color::rgb(58, 64, 75).with_alpha(0.58)
            } else {
                Color::rgb(210, 216, 226).with_alpha(0.55)
            },
            accent_soft: blue.with_alpha(if dark { 0.16 } else { 0.13 }),
        }
    }
}

const fn font(size: f32) -> Font {
    Font::new(RIME_FONT, size)
}

const fn min_font(size: f32) -> Font {
    Font::new(MINIMAL_FONT, size)
}

fn glyph(cx: &Cx, code: impl IntoProp<u32>, size: f32, color: impl IntoProp<Color>) -> Text {
    let code = code.into_prop().shared();
    let color = color.into_prop().shared();
    let text = {
        let code = code.clone();
        move || char::from_u32(code()).map(String::from).unwrap_or_default()
    };
    let cx = cx.clone();
    Text::new(text).style(move || {
        let f = font(size);
        let shown = char::from_u32(code()).map(String::from).unwrap_or_default();
        let ink = cx.measure_text(&shown, f).ink;
        let style = Style::new().font(f).color(color());
        if ink.width > 0.0 {
            style.width(ink.width.ceil()).translate(-ink.x, 0.0)
        } else {
            style
        }
    })
}

fn boxed(height: f32, child: impl Widget) -> Row {
    Row::new()
        .align(Align::Center)
        .style(Style::new().height(height))
        .child(child)
}

fn rise_steps(delay: u32, transition: Transition) -> Vec<Step<f32>> {
    let mut steps = Vec::new();
    if delay > 0 {
        steps.push(Step::hold(delay));
    }
    steps.push(Step::to(1.0, transition));
    steps
}

fn layout_label(name: &str) -> String {
    match name {
        "Hebrew" => "HE".into(),
        "English (US)" => "US".into(),
        "" => "??".into(),
        name => name.chars().take(2).collect::<String>().to_uppercase(),
    }
}

fn on_sway() -> bool {
    std::env::var_os("SWAYSOCK").is_some()
}

fn switch_kbd(cx: &Cx) {
    if on_sway() {
        cx.sway().dispatch("input type:keyboard xkb_switch_layout next");
        return;
    }
    let mut cmd = std::process::Command::new("hyprctl");
    cmd.args(["switchxkblayout", "all", "next"]);
    cx.exec_detached(cmd);
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Phase {
    Idle,
    Busy,
    Fail,
    Ok,
}

#[derive(Clone, Copy)]
struct State {
    user: Signal<String>,
    text: Signal<String>,
    editing_user: Signal<bool>,
    phase: Signal<Phase>,
    message: Signal<String>,
    shakes: Signal<u32>,
    kbd: Signal<String>,
    session_idx: Signal<usize>,
    session_open: Signal<bool>,
}

fn main() {
    crabshell::run(greeter);
}

fn greeter(cx: &Cx) {
    cx.set_text_hinting(TextHinting::Normal);
    cx.set_subpixel_order(SubpixelOrder::Auto);
    let pal = Palette::load();
    let mode = LayoutMode::load();
    let sessions: Rc<Vec<SessionEntry>> = Rc::new(discover_sessions());
    let initial_session = load_saved_session_index(&sessions);

    let default_user = detect_user();
    let greetd = cx.greetd();
    let gstate = greetd.state();
    let state = State {
        user: cx.signal(default_user.clone()),
        text: cx.signal(String::new()),
        editing_user: cx.signal(false),
        phase: cx.signal(Phase::Idle),
        message: cx.signal(String::new()),
        shakes: cx.signal(0),
        kbd: cx.signal(String::from("US")),
        session_idx: cx.signal(initial_session),
        session_open: cx.signal(false),
    };
    let pending = cx.signal(None::<String>);

    // The standalone Sway session starts with US as its first layout.
    if on_sway() {
        cx.sway().on_event(&[SwayEventKind::Input], move |event| {
            if let Ok(json) = serde_json::from_str::<Value>(&event.data)
                && json["input"]["type"] == "keyboard"
                && let Some(name) = json["input"]["xkb_active_layout_name"].as_str()
            {
                state.kbd.set(layout_label(name));
            }
        });
    } else {
        let devices = cx.process(|| ["hyprctl", "devices", "-j"]);
        let (out, status) = (devices.stdout(), devices.exit_status());
        cx.effect(move || {
            if status.get().is_none() {
                return;
            }
            let Ok(json) = out.with(|t| serde_json::from_str::<Value>(t)) else {
                return;
            };
            if let Some(kbds) = json["keyboards"].as_array()
                && let Some(name) = kbds
                    .iter()
                    .find(|k| k["main"].as_bool() == Some(true))
                    .or_else(|| kbds.first())
                    .and_then(|k| k["active_keymap"].as_str())
            {
                state.kbd.set(layout_label(name));
            }
        });
        cx.hyprland().on_event(move |ev| {
            if ev.name == "activelayout" {
                let parts = ev.parse(2);
                if let Some(name) = parts.get(1) {
                    state.kbd.set(layout_label(name));
                }
            }
        });
    }

    // Start a greetd session for the detected user right away so the user can type immediately.
    greetd.create_session(&default_user);

    // React to greetd state transitions
    {
        let (greetd, shell, sessions) = (greetd.clone(), cx.clone(), Rc::clone(&sessions));
        cx.effect(move || match gstate.get() {
            GreetState::Asking { .. } => {
                if let Some(answer) = pending.get_untracked() {
                    pending.set(None);
                    state.phase.set(Phase::Busy);
                    greetd.respond(&answer);
                } else if state.phase.get_untracked() == Phase::Busy {
                    state.phase.set(Phase::Idle);
                }
            }
            GreetState::Authenticated => {
                state.phase.set(Phase::Ok);
                state.message.set(String::new());
                let idx = state.session_idx.get_untracked().min(sessions.len() - 1);
                let chosen = &sessions[idx];
                save_user(&state.user.get_untracked());
                save_session_id(&chosen.id);
                greetd.start_session(chosen.cmd.clone(), chosen.env.clone());
            }
            GreetState::Started => {
                shell.exit(0);
            }
            GreetState::Failed { message, auth } => {
                pending.set(None);
                state.text.set(String::new());
                state.phase.set(Phase::Fail);
                let shown = if auth {
                    if message.trim().is_empty() {
                        "Wrong password".to_owned()
                    } else {
                        message
                    }
                } else if message.trim().is_empty() {
                    "Login failed".to_owned()
                } else {
                    message
                };
                state.message.set(shown);
                state.shakes.update(|n| *n += 1);
                if auth {
                    greetd.create_session(&state.user.get_untracked());
                }
            }
            _ => {}
        });
    }

    let submit: Rc<dyn Fn()> = Rc::new({
        let greetd = greetd.clone();
        move || {
            if matches!(state.phase.get_untracked(), Phase::Busy | Phase::Ok) {
                return;
            }
            if state.editing_user.get_untracked() {
                let next_user = state.user.get_untracked().trim().to_owned();
                if next_user.is_empty() {
                    state.shakes.update(|n| *n += 1);
                    return;
                }
                state.user.set(next_user.clone());
                state.editing_user.set(false);
                state.text.set(String::new());
                state.message.set(String::new());
                greetd.cancel();
                greetd.create_session(&next_user);
                return;
            }
            let answer = state.text.get_untracked();
            if answer.is_empty() {
                state.shakes.update(|n| *n += 1);
                return;
            }
            state.text.set(String::new());
            state.message.set(String::new());
            match gstate.get_untracked() {
                GreetState::Asking { .. } => {
                    state.phase.set(Phase::Busy);
                    greetd.respond(&answer);
                }
                GreetState::Idle | GreetState::Failed { .. } => {
                    pending.set(Some(answer));
                    state.phase.set(Phase::Busy);
                    greetd.create_session(&state.user.get_untracked());
                }
                GreetState::Busy => {
                    pending.set(Some(answer));
                    state.phase.set(Phase::Busy);
                }
                _ => {}
            }
        }
    });

    cx.per_output(move |cx, output| {
        let submit = Rc::clone(&submit);
        let sessions = Rc::clone(&sessions);
        match mode {
            LayoutMode::Rime => view_rime(cx, output, pal, state, sessions, submit),
            LayoutMode::Minimal => view_minimal(cx, output, pal, state, sessions, submit),
        }
    });
}

fn output_size(cx: &Cx, output: &Output) -> Memo<(f32, f32)> {
    let outputs = cx.outputs();
    let name = output.name();
    cx.memo(move || {
        outputs.with(|all| {
            all.iter()
                .find(|o| o.name == name)
                .map_or((1920.0, 1080.0), |o| (o.width as f32, o.height as f32))
        })
    })
}

fn session_picker(
    cx: &Cx,
    p: Palette,
    state: State,
    sessions: Rc<Vec<SessionEntry>>,
    size: Memo<(f32, f32)>,
    minimal: bool,
    opacity: impl Fn() -> f32 + Copy + 'static,
) -> Stack {
    let row_h = if minimal { 34.0 } else { 32.0 };
    let menu_pad = if minimal { 0.0 } else { 6.0 };
    let menu_w = 240.0;
    let menu_h = sessions.len() as f32 * row_h + menu_pad * 2.0;

    let current_name = {
        let sessions = Rc::clone(&sessions);
        move || {
            let idx = state.session_idx.get().min(sessions.len() - 1);
            sessions[idx].name.clone()
        }
    };

    let trigger_hovered = cx.signal(false);
    let trigger = Button::new(
        Row::new()
            .align(Align::Center)
            .gap(8)
            .style(move || {
                if minimal {
                    Style::new()
                        .height(38.0)
                        .padding(0, 10)
                        .radius(0.0)
                        .border(1.0, if state.session_open.get() { p.blue } else { p.line })
                } else {
                    Style::new()
                        .height(38.0)
                        .padding(0, 12)
                        .radius(10.0)
                        .background(if trigger_hovered.get() || state.session_open.get() {
                            p.card2
                        } else {
                            p.glass_strong
                        })
                        .border(1.0, p.highlight)
                }
            })
            .child(Text::new(current_name).style(move || {
                if minimal {
                    Style::new().font(min_font(14.0)).color(p.fg)
                } else {
                    Style::new().font(font(13.0)).color(p.fg)
                }
            }))
            .child(
                Text::new(move || String::from(if state.session_open.get() { "v" } else { "^" })).style(
                    move || {
                        let col = if state.session_open.get() {
                            p.blue
                        } else {
                            p.comment
                        };
                        if minimal {
                            Style::new().font(min_font(14.0)).color(col)
                        } else {
                            Style::new().font(font(12.0)).color(col)
                        }
                    },
                ),
            ),
    )
    .hovered(trigger_hovered)
    .cursor(CursorShape::Pointer)
    .style(move || {
        let (_, h) = size.get();
        Style::new()
            .left(24.0)
            .top(h - 62.0)
            .opacity(opacity())
    })
    .on_click(move |_| state.session_open.update(|v| *v = !*v));

    let items = sessions.iter().enumerate().fold(
        Column::new().style(move || {
            if minimal {
                Style::new()
                    .width(menu_w)
                    .radius(0.0)
                    .background(p.mantle)
                    .border(1.0, p.line)
            } else {
                Style::new()
                    .width(menu_w)
                    .padding(6, 6)
                    .radius(10.0)
                    .background(p.glass_strong)
                    .border(1.0, p.highlight)
            }
        }),
        |col, (i, entry)| {
            let label_text = entry.name.clone();
            let hovered = cx.signal(false);
            let active = move || state.session_idx.get() == i;
            let btn = Button::new(
                Row::new()
                    .align(Align::Center)
                    .gap(8)
                    .style(move || {
                        if minimal {
                            Style::new()
                                .width(menu_w)
                                .height(row_h)
                                .padding(0, 12)
                                .radius(0.0)
                                .background(if active() {
                                    p.surface
                                } else {
                                    Color::rgba(0, 0, 0, 0)
                                })
                        } else {
                            Style::new()
                                .width(menu_w - 12.0)
                                .height(row_h)
                                .padding(0, 10)
                                .radius(7.0)
                                .background(if active() {
                                    p.accent_soft
                                } else if hovered.get() {
                                    p.card2
                                } else {
                                    Color::rgba(0, 0, 0, 0)
                                })
                        }
                    })
                    .child(
                        Text::new(move || {
                            if minimal {
                                if active() {
                                    format!("* {label_text}")
                                } else {
                                    format!("  {label_text}")
                                }
                            } else {
                                label_text.clone()
                            }
                        })
                        .elide(Elide::End)
                        .style(move || {
                            let col = if active() { p.blue } else { p.fg };
                            if minimal {
                                Style::new().font(min_font(14.0)).color(col).grow(1.0)
                            } else {
                                Style::new().font(font(13.0)).color(col).grow(1.0)
                            }
                        }),
                    ),
            )
            .hovered(hovered)
            .cursor(CursorShape::Pointer)
            .on_click(move |_| {
                state.session_idx.set(i);
                state.session_open.set(false);
            });
            col.child(btn)
        },
    );

    let popup = Row::new()
        .visible(move || state.session_open.get())
        .style(move || {
            let (_, h) = size.get();
            Style::new()
                .left(24.0)
                .top((h - 62.0 - menu_h - 8.0).max(16.0))
        })
        .child(items);

    Stack::new().child(trigger).child(popup)
}

fn view_minimal(
    cx: &Cx,
    output: &Output,
    p: Palette,
    state: State,
    sessions: Rc<Vec<SessionEntry>>,
    submit: Rc<dyn Fn()>,
) -> PanelWindow {
    let size = output_size(cx, output);
    let ok = move || state.phase.get() == Phase::Ok;
    let busy = move || state.phase.get() == Phase::Busy;
    let clock = cx.clock(Precision::Minute);

    let submit_pw = Rc::clone(&submit);
    let pw_input = TextInput::new(state.text)
        .password(true)
        .max_length(Some(256))
        .read_only(move || busy() || ok() || state.editing_user.get())
        .focus(move || !state.editing_user.get())
        .on_accept(move |_, _| submit_pw())
        .style(
            Style::new()
                .width(1.0)
                .height(1.0)
                .opacity(0.0)
                .left(0.0)
                .top(0.0),
        );

    let masked = cx.memo(move || {
        let n = state.text.with(|t| t.chars().count()).min(14);
        if n == 0 {
            String::new()
        } else {
            "*".repeat(n)
        }
    });

    let kbd_btn = Button::new(
        Text::new(move || state.kbd.get()).style(Style::new().font(min_font(14.0)).color(p.blue)),
    )
    .style(Style::new().height(MIN_INPUT_H).padding(0, 2).radius(0.0).shrink(0.0))
    .cursor(CursorShape::Pointer)
    .on_click(switch_kbd);

    let input_box = Row::new()
        .align(Align::Center)
        .gap(8)
        .style(move || {
            let border = if state.phase.get() == Phase::Fail {
                p.red
            } else if ok() {
                p.green
            } else {
                p.line
            };
            Style::new()
                .width(MIN_INPUT_W)
                .height(MIN_INPUT_H)
                .padding(0, 10)
                .radius(0.0)
                .border(1.0, border)
        })
        .child(
            Text::new(">").style(move || {
                Style::new()
                    .font(min_font(16.0))
                    .color(if ok() { p.green } else { p.blue })
            }),
        )
        .child(
            Text::new(move || {
                if busy() {
                    "checking...".into()
                } else if masked.with(String::is_empty) {
                    "password".into()
                } else {
                    format!("{}_", masked.get())
                }
            })
            .elide(Elide::End)
            .style(move || {
                let c = if busy() || masked.with(String::is_empty) {
                    p.comment
                } else {
                    p.fg_bright
                };
                Style::new()
                    .font(min_font(16.0))
                    .color(c)
                    .grow(1.0)
                    .shrink(1.0)
                    .min_width(0.0)
            }),
        )
        .child(kbd_btn);

    let submit_user = Rc::clone(&submit);
    let user_row = Stack::new()
        .child(
            Button::new(
                Text::new(move || state.user.get()).style(
                    Style::new()
                        .font(min_font(22.0).weight(DEMI_BOLD))
                        .color(p.fg_bright),
                ),
            )
            .visible(move || !state.editing_user.get())
            .cursor(CursorShape::Pointer)
            .on_click(move |_| state.editing_user.set(true)),
        )
        .child(
            TextInput::new(state.user)
                .focus(move || state.editing_user.get())
                .visible(move || state.editing_user.get())
                .on_accept(move |_, _| submit_user())
                .style(
                    Style::new()
                        .width(MIN_INPUT_W)
                        .height(MIN_INPUT_H)
                        .padding(0, 10)
                        .radius(0.0)
                        .border(1.0, p.blue)
                        .font(min_font(16.0))
                        .color(p.fg_bright),
                ),
        );

    let lower = Column::new()
        .gap(13)
        .align(Align::Center)
        .child(user_row)
        .child(input_box)
        .child(boxed(
            20.0,
            Text::new(move || state.message.get())
                .visible(move || !state.message.with(String::is_empty))
                .style(Style::new().font(min_font(14.0)).color(p.red)),
        ));

    let tnum = min_font(128.0)
        .weight(DEMI_BOLD)
        .features(&[FontFeature::TABULAR_NUMBERS]);
    let content = Column::new()
        .align(Align::Center)
        .style(move || Style::new().width(size.get().0).height(size.get().1))
        .child(Row::new().style(Style::new().height(190.0)))
        .child(boxed(
            180.0,
            Text::new(move || clock.get().strftime("%H:%M").to_string())
                .style(Style::new().font(tnum).color(p.fg_bright)),
        ))
        .child(Row::new().style(Style::new().height(14.0)))
        .child(
            Text::new(move || clock.get().strftime("%A, %-d %B").to_string())
                .style(Style::new().font(min_font(22.0)).color(p.muted)),
        )
        .child(Spacer::new())
        .child(lower)
        .child(Row::new().style(Style::new().height(160.0)));

    let actions = Row::new()
        .gap(16)
        .align(Align::Center)
        .style(move || {
            let (w, h) = size.get();
            Style::new().left(w - 110.0).top(h - 62.0).height(38.0)
        })
        .child(
            Button::new(
                Text::new("REB").style(Style::new().font(min_font(14.0)).color(p.red.with_alpha(0.85))),
            )
            .style(Style::new().height(38.0).padding(0, 4).radius(0.0))
            .cursor(CursorShape::Pointer)
            .on_click(|cx| cx.logind().reboot()),
        )
        .child(
            Button::new(
                Text::new("OFF").style(Style::new().font(min_font(14.0)).color(p.red.with_alpha(0.85))),
            )
            .style(Style::new().height(38.0).padding(0, 4).radius(0.0))
            .cursor(CursorShape::Pointer)
            .on_click(|cx| cx.logind().power_off()),
        );

    let sessions_ui = session_picker(cx, p, state, sessions, size, true, || 1.0);

    PanelWindow::new(output)
        .anchors(Edge::Top | Edge::Bottom | Edge::Left | Edge::Right)
        .exclusive_zone(-1)
        .layer(Layer::Overlay)
        .namespace("rime-greeter")
        .keyboard_focus(KeyboardFocus::Exclusive)
        .on_key(move |_, event| {
            if event.key == Key::Escape {
                if state.session_open.get_untracked() {
                    state.session_open.set(false);
                    return true;
                }
                if state.editing_user.get_untracked() {
                    state.editing_user.set(false);
                    return true;
                }
            }
            false
        })
        .child(
            Stack::new()
                .style(move || {
                    Style::new()
                        .width(size.get().0)
                        .height(size.get().1)
                        .background(p.mantle)
                })
                .child(pw_input)
                .child(content)
                .child(sessions_ui)
                .child(actions),
        )
}

fn view_rime(
    cx: &Cx,
    output: &Output,
    p: Palette,
    state: State,
    sessions: Rc<Vec<SessionEntry>>,
    submit: Rc<dyn Fn()>,
) -> PanelWindow {
    let size = output_size(cx, output);
    let ok = move || state.phase.get() == Phase::Ok;
    let busy = move || state.phase.get() == Phase::Busy;
    let clock = cx.clock(Precision::Minute);

    let enter = |delay: u32, transition: Transition| {
        let value = cx.sequence_now(0.0, rise_steps(delay, transition)).value();
        move || value.get()
    };
    let fade = enter(0, Transition::new(380).easing(SNAP_CURVE));
    let clock_in = enter(80, Transition::new(457).easing(PANEL_CURVE));
    let date_in = enter(140, Transition::new(457).easing(PANEL_CURVE));
    let lower_in = enter(180, Transition::new(457).easing(PANEL_CURVE));

    let shake = cx.sequence(
        0.0,
        move || state.shakes.get(),
        move || {
            let q = |ms, to: f32, e| Step::to(to, Transition::new(ms).easing(e));
            vec![
                q(70, -14.0, Easing::OutQuad),
                q(90, 12.0, Easing::InOutQuad),
                q(85, -8.0, Easing::InOutQuad),
                q(80, 5.0, Easing::InOutQuad),
                q(95, 0.0, Easing::OutQuad),
            ]
        },
    );

    // The picture the user's shell shares with cx.share_wallpaper.
    let wall_path = cx.shared_wallpaper().unwrap_or_default();
    let wall_status = cx.signal(ImageStatus::Empty);
    let wall = Image::new(wall_path)
        .width(move || (size.get().0 + 120.0) as u32)
        .height(move || (size.get().1 + 120.0) as u32)
        .decode_size(move || {
            let (w, h) = size.get();
            Some((
                ((w + 120.0) * 0.5).round() as u32,
                ((h + 120.0) * 0.5).round() as u32,
            ))
        })
        .fit(Fit::Cover)
        .blur(32.0)
        .status(wall_status)
        .visible(move || wall_status.get() == ImageStatus::Ready)
        .style(Style::new().left(-60.0).top(-60.0));

    let scrim = Row::new().style(Style::new().background(p.base.with_alpha(if p.dark {
        0.38
    } else {
        0.30
    })));

    let submit_pw = Rc::clone(&submit);
    let pw_input = TextInput::new(state.text)
        .password(true)
        .max_length(Some(256))
        .read_only(move || busy() || ok() || state.editing_user.get())
        .focus(move || !state.editing_user.get())
        .on_accept(move |_, _| submit_pw())
        .style(
            Style::new()
                .width(1.0)
                .height(1.0)
                .opacity(0.0)
                .left(0.0)
                .top(0.0),
        );

    let dots_fit = ((340.0 - 2.0 * (14.0 + 30.0_f32.max(20.0) + 12.0) + 8.0) / 18.0)
        .floor()
        .max(0.0) as usize;
    let count = cx.memo(move || state.text.with(|t| t.chars().count()));
    let dim = cx.animate(
        move || if busy() { 0.45 } else { 1.0 },
        || Transition::new(160).easing(Easing::Linear),
    );
    let dots = Row::new()
        .gap(8)
        .align(Align::Center)
        .style(move || Style::new().opacity(dim.get()))
        .children_keyed(
            move || (0..count.get().min(dots_fit)).collect::<Vec<_>>(),
            |i| *i,
            move |cx, _| {
                let grow = cx
                    .sequence_now(
                        0.0,
                        rise_steps(0, Transition::new(589).easing(BOUNCY_CURVE)),
                    )
                    .value();
                Row::new().style(move || {
                    Style::new()
                        .width(10.0)
                        .height(10.0)
                        .radius(5.0)
                        .background(p.fg_bright)
                        .scale(grow.get())
                })
            },
        );

    let chip = Button::new(
        Row::new()
            .align(Align::Center)
            .justify(Justify::Center)
            .style(
                Style::new()
                    .min_width(30.0)
                    .padding(0, 6)
                    .height(20.0)
                    .radius(5.0)
                    .background(p.accent_soft),
            )
            .child(
                Text::new(move || state.kbd.get()).style(
                    Style::new()
                        .font(font(12.0).weight(DEMI_BOLD))
                        .color(p.blue),
                ),
            ),
    )
    .on_click(switch_kbd);

    let pill = Row::new()
        .align(Align::Center)
        .gap(12)
        .style(move || {
            Style::new()
                .width(340.0)
                .height(48.0)
                .padding(0, 14)
                .radius(11.0)
                .background(p.glass_strong)
                .border(1.5, if ok() { p.green } else { p.blue })
                .translate(shake.value().get(), 0.0)
        })
        .child(
            Row::new()
                .justify(Justify::Center)
                .style(Style::new().width(20.0))
                .child(glyph(
                    cx,
                    move || if ok() { 0xF012C } else { 0xF033E },
                    18.0,
                    move || if ok() { p.green } else { p.muted },
                )),
        )
        .child(
            Stack::new()
                .style(Style::new().grow(1.0).height(48.0).clip(true))
                .child(
                    Row::new()
                        .align(Align::Center)
                        .justify(Justify::Center)
                        .visible(move || count.get() == 0)
                        .child(
                            Text::new("Password")
                                .style(Style::new().font(font(13.0)).color(p.comment)),
                        ),
                )
                .child(
                    Row::new()
                        .align(Align::Center)
                        .justify(Justify::Center)
                        .child(dots),
                ),
        )
        .child(chip);

    let submit_user = Rc::clone(&submit);
    let user_row = Stack::new()
        .child(
            Button::new(
                Text::new(move || state.user.get()).style(
                    Style::new()
                        .font(font(16.0).weight(DEMI_BOLD))
                        .color(p.fg_bright),
                ),
            )
            .visible(move || !state.editing_user.get())
            .on_click(move |_| state.editing_user.set(true)),
        )
        .child(
            TextInput::new(state.user)
                .focus(move || state.editing_user.get())
                .visible(move || state.editing_user.get())
                .on_accept(move |_, _| submit_user())
                .style(
                    Style::new()
                        .width(180.0)
                        .height(30.0)
                        .padding(4, 10)
                        .radius(8.0)
                        .background(p.glass_strong)
                        .border(1.0, p.blue)
                        .font(font(15.0))
                        .color(p.fg_bright),
                ),
        );

    let message_fade = cx.animate(
        move || {
            if state.message.with(String::is_empty) {
                0.0
            } else {
                1.0
            }
        },
        || Transition::new(160).easing(Easing::Linear),
    );

    let lower = Column::new()
        .gap(13)
        .align(Align::Center)
        .style(move || {
            Style::new()
                .opacity(lower_in() * fade())
                .translate(0.0, 40.0 * (1.0 - lower_in()))
        })
        .child(
            Row::new()
                .align(Align::Center)
                .justify(Justify::Center)
                .style(
                    Style::new()
                        .width(64.0)
                        .height(64.0)
                        .radius(18.0)
                        .background(p.glass_strong)
                        .border(1.0, p.highlight),
                )
                .child(glyph(cx, 0xF0004, 32.0, move || p.fg)),
        )
        .child(user_row)
        .child(pill)
        .child(boxed(
            20.0,
            Text::new(move || state.message.get()).style(move || {
                Style::new()
                    .font(font(13.0))
                    .color(p.red)
                    .opacity(message_fade.get())
            }),
        ));

    let tnum = font(152.0)
        .weight(300)
        .letter_spacing(-6.0)
        .features(&[FontFeature::TABULAR_NUMBERS]);
    let content = Column::new()
        .align(Align::Center)
        .style(move || Style::new().width(size.get().0).height(size.get().1))
        .child(Row::new().style(Style::new().height(190.0)))
        .child(
            boxed(
                180.0,
                Text::new(move || clock.get().strftime("%H:%M").to_string())
                    .style(Style::new().font(tnum).color(p.fg_bright)),
            )
            .style(move || {
                Style::new()
                    .height(180.0)
                    .opacity(clock_in() * fade())
                    .translate(0.0, -40.0 * (1.0 - clock_in()))
            }),
        )
        .child(Row::new().style(Style::new().height(14.0)))
        .child(
            Text::new(move || clock.get().strftime("%A, %-d %B").to_string()).style(move || {
                Style::new()
                    .font(font(22.0))
                    .color(p.fg)
                    .opacity(date_in() * fade())
                    .translate(0.0, -20.0 * (1.0 - date_in()))
            }),
        )
        .child(Spacer::new())
        .child(lower)
        .child(Row::new().style(Style::new().height(160.0)));

    let power_btn = |code: u32, act: fn(&Cx)| {
        let hovered = cx.signal(false);
        Button::new(
            Row::new()
                .align(Align::Center)
                .justify(Justify::Center)
                .style(move || {
                    Style::new()
                        .width(38.0)
                        .height(38.0)
                        .radius(10.0)
                        .background(if hovered.get() {
                            p.card2
                        } else {
                            p.glass_strong
                        })
                        .border(1.0, p.highlight)
                })
                .child(glyph(cx, code, 18.0, move || p.fg)),
        )
        .hovered(hovered)
        .on_click(act)
    };

    let actions = Row::new()
        .gap(8)
        .style(move || {
            let (w, h) = size.get();
            Style::new()
                .left(w - 108.0)
                .top(h - 62.0)
                .opacity(lower_in() * fade())
        })
        .child(power_btn(0xF0709, |cx| cx.logind().reboot()))
        .child(power_btn(0xF0425, |cx| cx.logind().power_off()));

    let sessions_ui = session_picker(cx, p, state, sessions, size, false, move || lower_in() * fade());

    let backdrop = Stack::new()
        .style(move || {
            Style::new()
                .width(size.get().0)
                .height(size.get().1)
                .clip(true)
                .opacity(fade())
        })
        .child(Row::new().child(wall))
        .child(scrim);

    PanelWindow::new(output)
        .anchors(Edge::Top | Edge::Bottom | Edge::Left | Edge::Right)
        .exclusive_zone(-1)
        .layer(Layer::Overlay)
        .namespace("rime-greeter")
        .keyboard_focus(KeyboardFocus::Exclusive)
        .on_key(move |_, event| {
            if event.key == Key::Escape {
                if state.session_open.get_untracked() {
                    state.session_open.set(false);
                    return true;
                }
                if state.editing_user.get_untracked() {
                    state.editing_user.set(false);
                    return true;
                }
            }
            false
        })
        .child(
            Stack::new()
                .style(move || {
                    Style::new()
                        .width(size.get().0)
                        .height(size.get().1)
                        .background(p.base)
                })
                .child(backdrop)
                .child(pw_input)
                .child(content)
                .child(sessions_ui)
                .child(actions),
        )
}

fn parse_passwd_user(passwd: &str) -> Option<String> {
    for line in passwd.lines() {
        let mut fields = line.split(':');
        let (Some(name), Some(_), Some(uid_str), Some(_), Some(_), Some(_), Some(shell)) = (
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
        ) else {
            continue;
        };
        let Ok(uid) = uid_str.parse::<u32>() else {
            continue;
        };
        if !name.is_empty()
            && (1000..65534).contains(&uid)
            && !shell.ends_with("/nologin")
            && !shell.ends_with("/false")
        {
            return Some(name.to_owned());
        }
    }
    None
}

fn detect_user() -> String {
    if let Ok(raw) = std::fs::read_to_string(PathBuf::from(CACHE_DIR).join("user")) {
        let saved = raw.trim();
        if !saved.is_empty() {
            return saved.to_owned();
        }
    }
    if let Ok(passwd) = std::fs::read_to_string("/etc/passwd")
        && let Some(user) = parse_passwd_user(&passwd)
    {
        return user;
    }
    String::from("user")
}

fn save_user(name: &str) {
    let trimmed = name.trim();
    if !trimmed.is_empty() {
        let _ = std::fs::write(PathBuf::from(CACHE_DIR).join("user"), format!("{trimmed}\n"));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn maps_keyboard_layout_labels() {
        assert_eq!(layout_label("English (US)"), "US");
        assert_eq!(layout_label("Hebrew"), "HE");
        assert_eq!(layout_label("German"), "GE");
        assert_eq!(layout_label(""), "??");
    }

    #[test]
    fn palette_switches_dark_and_frost() {
        let dark = Palette::from_dark(true);
        let frost = Palette::from_dark(false);
        assert!(dark.dark);
        assert!(!frost.dark);
        assert_ne!(dark.base, frost.base);
    }

    #[test]
    fn parses_layout_mode() {
        assert_eq!(LayoutMode::parse("minimal\n"), LayoutMode::Minimal);
        assert_eq!(LayoutMode::parse("rime"), LayoutMode::Rime);
        assert_eq!(LayoutMode::parse(""), LayoutMode::Rime);
    }

    #[test]
    fn parses_desktop_sessions_and_exec() {
        let uwsm = "[Desktop Entry]\nName=Hyprland (uwsm-managed)\nExec=uwsm start -e -D Hyprland hyprland.desktop\nDesktopNames=Hyprland\n";
        let s = parse_desktop_session(Path::new("hyprland-uwsm.desktop"), uwsm, "wayland").unwrap();
        assert_eq!(s.id, "wayland:hyprland-uwsm");
        assert_eq!(s.name, "Hyprland (uwsm-managed)");
        assert_eq!(
            s.cmd,
            vec!["uwsm", "start", "-e", "-D", "Hyprland", "hyprland.desktop"]
        );
        assert!(s.env.is_empty());

        let sway = "[Desktop Entry]\nName=Sway\nExec=/usr/bin/sway\nDesktopNames=sway\n";
        let s2 = parse_desktop_session(Path::new("sway.desktop"), sway, "wayland").unwrap();
        assert_eq!(s2.cmd, vec!["/usr/bin/sway"]);
        assert_eq!(
            s2.env,
            vec!["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=sway"]
        );
    }

    #[test]
    fn detects_regular_user_from_passwd() {
        let sample = "\
root:x:0:0:root:/root:/bin/bash
greeter:x:970:970:greetd:/var/lib/greetd:/usr/bin/nologin
svc:x:1001:1001:svc:/var/empty:/bin/false
alice:x:1000:1000:Alice:/home/alice:/usr/bin/fish
nobody:x:65534:65534:Nobody:/:/usr/bin/nologin
";
        assert_eq!(parse_passwd_user(sample).as_deref(), Some("alice"));
        assert_eq!(parse_passwd_user("root:x:0:0:root:/root:/bin/bash\n"), None);
    }
}
