//! Native wallpaper service: draws the desktop wallpaper on Layer::Background
//! per output, manages the compositor wallpaper symlink, dark/light variant
//! twin matching, and renders original files losslessly (avoiding JPEG color
//! shifts against the solid mantle bar).

use std::fs::{self, Permissions};
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::{Path, PathBuf};

use crabshell::prelude::*;

use crate::services::session;
use crate::theme::{Theme, home, state_dir};

#[derive(Clone, Copy)]
pub struct Walls {
  pub current: Signal<Option<PathBuf>>,
  pub list: Memo<Vec<PathBuf>>,
  dark: Memo<bool>,
}

const THEME_DIR: &str = "minimal";

fn wall_dir() -> PathBuf {
  home().join("Pictures/Wallpapers").join(THEME_DIR)
}

fn in_theme_dir(path: &Path) -> bool {
  let dir = fs::canonicalize(wall_dir()).unwrap_or_else(|_| wall_dir());
  let canon = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
  canon.starts_with(&dir)
}

fn wall_link() -> PathBuf {
  home().join(if session::is_sway() {
    ".config/sway/wallpaper"
  } else {
    ".config/hypr/wallpaper"
  })
}

fn is_image(path: &Path) -> bool {
  path
    .extension()
    .and_then(|x| x.to_str())
    .is_some_and(|e| matches!(e.to_ascii_lowercase().as_str(), "png" | "jpg" | "jpeg" | "webp"))
}

fn is_frost(path: &Path) -> bool {
  path
    .file_stem()
    .and_then(|s| s.to_str())
    .is_some_and(|s| s.ends_with("-frost"))
}

fn fits(path: &Path, dark: bool) -> bool {
  is_frost(path) == !dark
}

fn variant_name(dark: bool) -> &'static str {
  if dark { "rime" } else { "rime-frost" }
}

fn state_file(dark: bool) -> PathBuf {
  state_dir().join(format!("wallpaper-{THEME_DIR}-{}", variant_name(dark)))
}

fn standin_file() -> PathBuf {
  state_dir().join(format!("standin-{THEME_DIR}"))
}

fn saved_for(dark: bool) -> Option<PathBuf> {
  let raw = fs::read_to_string(state_file(dark)).ok()?;
  let trimmed = raw.trim();
  if trimmed.is_empty() {
    return None;
  }
  let p = PathBuf::from(trimmed);
  fs::canonicalize(&p)
    .ok()
    .or(Some(p))
    .filter(|p| p.is_file() && in_theme_dir(p))
}

fn first_matching(dark: bool) -> Option<PathBuf> {
  let mut images: Vec<PathBuf> = fs::read_dir(wall_dir())
    .ok()?
    .filter_map(Result::ok)
    .map(|e| e.path())
    .filter(|p| p.is_file() && is_image(p))
    .collect();
  images.sort();
  images
    .iter()
    .find(|p| fits(p, dark))
    .or_else(|| images.first())
    .cloned()
}

fn resolve_initial(dark: bool) -> Option<PathBuf> {
  fs::canonicalize(wall_link())
    .ok()
    .filter(|p| p.is_file() && in_theme_dir(p) && fits(p, dark))
    .or_else(|| saved_for(dark).filter(|p| fits(p, dark)))
    .or_else(|| saved_for(!dark).and_then(|other| twin_for(&other, dark)))
    .or_else(|| first_matching(dark))
}

fn twin_for(path: &Path, dark: bool) -> Option<PathBuf> {
  let parent = path.parent()?;
  let stem = path.file_stem()?.to_str()?;
  let twin_stem = if dark {
    stem.strip_suffix("-frost")?.to_owned()
  } else {
    format!("{stem}-frost")
  };
  if let Some(ext) = path.extension().and_then(|e| e.to_str()) {
    let same_ext = parent.join(format!("{twin_stem}.{ext}"));
    if same_ext.is_file() && is_image(&same_ext) {
      return Some(same_ext);
    }
  }
  for ext in ["png", "jpg", "jpeg", "webp"] {
    let cand = parent.join(format!("{twin_stem}.{ext}"));
    if cand.is_file() {
      return Some(cand);
    }
  }
  None
}

fn atomic_symlink(target: &Path, link: &Path) {
  let Some(parent) = link.parent() else { return };
  let _ = fs::create_dir_all(parent);
  let name = link.file_name().and_then(|n| n.to_str()).unwrap_or("wallpaper");
  let tmp = parent.join(format!(".{name}.tmp.{}", std::process::id()));
  let _ = fs::remove_file(&tmp);
  if symlink(target, &tmp).is_ok() && fs::rename(&tmp, link).is_err() {
    let _ = fs::remove_file(&tmp);
  }
}

fn ensure_world_readable(path: &Path) {
  let dir = fs::canonicalize(wall_dir()).unwrap_or_else(|_| wall_dir());
  if !path.starts_with(&dir) {
    return;
  }
  if let Ok(meta) = fs::metadata(path) {
    let mode = meta.permissions().mode();
    if mode & 0o444 != 0o444 {
      let _ = fs::set_permissions(path, Permissions::from_mode(mode | 0o444));
    }
  }
}

impl Walls {
  pub fn new(cx: &Cx) -> Walls {
    let t = Theme::get(cx);
    let dark = cx.memo(move || t.pal.get().dark);
    let folder = cx.folder_view(wall_dir());
    let entries = folder.entries();
    let list = cx.memo(move || {
      let dark = dark.get();
      entries.with(|all| {
        let mut items: Vec<PathBuf> = all
          .iter()
          .filter(|e| !e.is_dir && is_image(&e.path) && fits(&e.path, dark))
          .map(|e| e.path.clone())
          .collect();
        items.sort();
        items
      })
    });
    let dark_now = dark.get_untracked();
    let initial = resolve_initial(dark_now);
    let current = cx.signal(initial.clone());

    let walls = Walls { current, list, dark };

    // Sync ~/.config/hypr/wallpaper and theme state when switching themes.
    if let Some(p) = initial
      && fs::canonicalize(wall_link()).ok().as_ref() != Some(&p)
    {
      walls.apply(p, dark_now, false);
    }

    // React to dark/light theme flips natively via match_variant.
    let mut first = true;
    cx.effect(move || {
      let is_dark = dark.get();
      if !std::mem::take(&mut first) {
        walls.match_variant(is_dark);
      }
    });

    cx.share_wallpaper(move || current.get().unwrap_or_default());

    walls
  }

  fn apply(self, path: PathBuf, dark: bool, clear_standin: bool) {
    let canonical = fs::canonicalize(&path).unwrap_or(path);
    if !canonical.is_file() {
      return;
    }
    let state = state_dir();
    let _ = fs::create_dir_all(&state);
    if clear_standin {
      let _ = fs::remove_file(standin_file());
    }
    atomic_symlink(&canonical, &wall_link());
    ensure_world_readable(&canonical);
    let line = format!("{}\n", canonical.display());
    let _ = fs::write(state_file(dark), &line);
    let _ = fs::write(state.join("wallpaper-current"), &line);
    self.current.set(Some(canonical));
  }

  pub fn set(self, path: PathBuf) {
    self.apply(path, self.dark.get_untracked(), true);
  }

  pub fn restore(self) {
    let dark = self.dark.get_untracked();
    if let Some(p) = resolve_initial(dark) {
      self.current.set(Some(p));
    }
  }

  pub fn match_variant(self, dark: bool) {
    let cur = self
      .current
      .get_untracked()
      .or_else(|| fs::canonicalize(wall_link()).ok())
      .filter(|p| p.is_file() && in_theme_dir(p));
    let last = saved_for(dark);
    let standin = fs::read_to_string(standin_file())
      .ok()
      .map(|s| PathBuf::from(s.trim()))
      .filter(|p| !p.as_os_str().is_empty());
    let _ = fs::remove_file(standin_file());

    if let Some(ref c) = cur
      && fits(c, dark)
    {
      self.apply(c.clone(), dark, false);
      return;
    }
    if cur.is_some()
      && cur == standin
      && let Some(ref l) = last
      && fits(l, dark)
    {
      self.apply(l.clone(), dark, false);
      return;
    }
    if let Some(ref c) = cur
      && let Some(twin) = twin_for(c, dark)
    {
      self.apply(twin, dark, false);
      return;
    }
    let pick = last.filter(|p| fits(p, dark)).or_else(|| first_matching(dark));
    if let Some(pick) = pick {
      self.apply(pick.clone(), dark, false);
      let _ = fs::write(standin_file(), format!("{}\n", pick.display()));
    } else if let Some(c) = cur {
      self.apply(c, dark, false);
    }
  }
}

/// Native per-output wallpaper surface on Layer::Background.
pub fn background(cx: &Cx, output: &Output) -> PanelWindow {
  let (t, walls) = (Theme::get(cx), super::Services::get(cx).walls);
  Wallpaper::new(move || walls.current.get().unwrap_or_default())
    .transition(move || ImageTransition::none())
    .window(cx, output)
    .namespace("minimal-wallpaper")
    .keyboard_focus(KeyboardFocus::None)
    .mask(Some(Region::empty()))
    .style(move || Style::new().background(t.pal.get().mantle))
}

#[cfg(test)]
mod tests {
  use super::*;

  #[test]
  fn detects_image_and_variant_fit() {
    let dark = Path::new("city-rime.png");
    let frost = Path::new("city-rime-frost.JPG");
    assert!(is_image(dark));
    assert!(is_image(frost));
    assert!(!is_image(Path::new("notes.txt")));
    assert!(fits(dark, true));
    assert!(!fits(dark, false));
    assert!(fits(frost, false));
    assert!(!fits(frost, true));
  }
}
