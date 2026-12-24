//! PIXODO core — state, economy rules, calm settlement and the voxel room model.
//!
//! The Dart side owns the UI and the 3D projection; everything that is a *rule*
//! lives here and is exposed through a tiny C ABI:
//!
//!   pixodo_new()                       -> default state (JSON)
//!   pixodo_dispatch(state, cmd)        -> {"state": {...}, "events": [...]}
//!   pixodo_catalog()                   -> room dims + shop items (with voxel boxes)
//!   pixodo_free(ptr)
//!
//! All JSON is UTF-8, keys are camelCase.

use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

pub const CALM_COIN_MIN: i64 = 10;
pub const INTERVALS: [i64; 5] = [1, 3, 7, 14, 30];
pub const THEMES: [&str; 11] = ["night", "day", "gb", "amber", "arcade", "sakura", "moss", "matcha", "fubuki", "cinnabar", "dosblue"];
pub const BACKGROUNDS: [&str; 4] = ["hills", "sea", "city", "desert"];
/// Farm plots (the field is a 4 x 3 grid).
pub const FIELD_PLOTS: usize = 12;
/// Room lighting scenes. 0 = night (default look).
pub const ROOM_SCENES: [&str; 4] = ["night", "dusk", "dawn", "day"];
/// Number of colourways a furniture item can be recoloured to (0 = original).
pub const TINTS: i64 = 6;

// ---------------------------------------------------------------- state

#[derive(Serialize, Deserialize, Clone, Default, Debug)]
#[serde(rename_all = "camelCase")]
pub struct Step {
    pub text: String,
    #[serde(default)]
    pub done: bool,
}

#[derive(Serialize, Deserialize, Clone, Default, Debug)]
#[serde(rename_all = "camelCase")]
pub struct Task {
    pub id: String,
    pub title: String,
    #[serde(default)]
    pub why: String,
    #[serde(default)]
    pub when: String,
    #[serde(default)]
    pub steps: Vec<Step>,
    #[serde(default)]
    pub done: bool,
    #[serde(default)]
    pub day: String,
    #[serde(default)]
    pub created: String,
    /// Reminder time "HH:MM" (empty = no reminder).
    #[serde(default)]
    pub at: String,
    /// Due / reminder date "YYYY-MM-DD" (empty = no date — `at` then means the next occurrence).
    #[serde(default)]
    pub due: String,
}

#[derive(Serialize, Deserialize, Clone, Default, Debug)]
#[serde(rename_all = "camelCase")]
pub struct Card {
    pub id: String,
    pub q: String,
    pub a: String,
    #[serde(default)]
    pub stage: usize,
    #[serde(default)]
    pub due: String,
}

#[derive(Serialize, Deserialize, Clone, Default, Debug)]
#[serde(rename_all = "camelCase")]
pub struct Crop {
    #[serde(default)]
    pub id: String,
    #[serde(default)]
    pub day: String,
    #[serde(default)]
    pub minutes: i64,
    #[serde(default)]
    pub dead: bool,
}

#[derive(Serialize, Deserialize, Clone, Default, Debug)]
#[serde(rename_all = "camelCase")]
pub struct Med {
    pub start_at: i64,
    pub minutes: i64,
    #[serde(default)]
    pub given: i64,
}

#[derive(Serialize, Deserialize, Clone, Debug)]
#[serde(rename_all = "camelCase")]
pub struct State {
    #[serde(default)]
    pub tasks: Vec<Task>,
    #[serde(default)]
    pub coins: i64,
    #[serde(default)]
    pub owned: Vec<String>,
    #[serde(default)]
    pub effort: BTreeMap<String, i64>,
    #[serde(default)]
    pub cards: Vec<Card>,
    #[serde(default)]
    pub med: Option<Med>,
    #[serde(default = "default_theme")]
    pub theme: String,
    #[serde(default = "default_calm_min")]
    pub calm_min: i64,
    #[serde(default)]
    pub seq: i64,
    #[serde(default)]
    pub current: String,
    #[serde(default = "default_lang")]
    pub lang: String,
    #[serde(default = "default_true")]
    pub sfx: bool,
    #[serde(default = "default_true")]
    pub haptics: bool,
    #[serde(default)]
    pub onboarded: bool,
    #[serde(default)]
    pub crops: Vec<Crop>,
    #[serde(default)]
    pub harvested: i64,
    /// ms epoch of the last change — the sync code picks the newer copy by this.
    #[serde(default)]
    pub updated_at: i64,
    #[serde(default = "default_bg")]
    pub bg: String,
    /// Room lighting scene: night | dusk | dawn | day
    #[serde(default = "default_room_scene")]
    pub room_scene: String,
    /// item id -> colourway index (0 = original)
    #[serde(default)]
    pub tints: BTreeMap<String, i64>,
    /// keep the Android foreground service running so reminders always fire
    #[serde(default = "default_true")]
    pub keep_alive: bool,
}

fn default_theme() -> String {
    "night".to_string()
}
fn default_calm_min() -> i64 {
    20
}
fn default_lang() -> String {
    "en".to_string()
}
fn default_true() -> bool {
    true
}
fn default_bg() -> String {
    "hills".to_string()
}
fn default_room_scene() -> String {
    "night".to_string()
}

impl Default for State {
    fn default() -> Self {
        State {
            tasks: vec![],
            coins: 0,
            owned: vec![],
            effort: BTreeMap::new(),
            cards: vec![],
            med: None,
            theme: default_theme(),
            calm_min: default_calm_min(),
            seq: 0,
            current: String::new(),
            lang: default_lang(),
            sfx: true,
            haptics: true,
            onboarded: false,
            crops: vec![],
            harvested: 0,
            updated_at: 0,
            bg: default_bg(),
            room_scene: default_room_scene(),
            tints: BTreeMap::new(),
            keep_alive: true,
        }
    }
}

// ---------------------------------------------------------------- date helpers

fn days_from_civil(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let mp = (m + 9) % 12;
    let doy = (153 * mp + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146097 + doe - 719468
}

fn civil_from_days(z: i64) -> (i64, i64, i64) {
    let z = z + 719468;
    let era = if z >= 0 { z } else { z - 146096 } / 146097;
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    (if m <= 2 { y + 1 } else { y }, m, d)
}

pub fn add_days(day: &str, n: i64) -> String {
    let parts: Vec<i64> = day.split('-').filter_map(|s| s.parse().ok()).collect();
    if parts.len() != 3 {
        return day.to_string();
    }
    let (y, m, d) = civil_from_days(days_from_civil(parts[0], parts[1], parts[2]) + n);
    format!("{:04}-{:02}-{:02}", y, m, d)
}

// ---------------------------------------------------------------- catalog (voxel room)

#[derive(Serialize, Clone, Copy)]
pub struct B3 {
    pub x0: f64,
    pub y0: f64,
    pub z0: f64,
    pub x1: f64,
    pub y1: f64,
    pub z1: f64,
    #[serde(rename = "c")]
    pub color: &'static str,
}

#[allow(clippy::too_many_arguments)]
const fn b(x0: f64, y0: f64, z0: f64, x1: f64, y1: f64, z1: f64, c: &'static str) -> B3 {
    B3 { x0, y0, z0, x1, y1, z1, color: c }
}

#[derive(Serialize)]
pub struct Item {
    pub id: &'static str,
    pub name: &'static str,
    pub cost: i64,
    pub boxes: Vec<B3>,
}

fn shelf_boxes() -> Vec<B3> {
    let mut bs = vec![b(0.0, 0.0, 1.9, 0.8, 3.9, 5.7, "#3b4261")];
    let cs = ["#7aa2f7", "#bb9af7", "#ff9e64", "#9ece6a", "#7dcfff", "#f7768e"];
    for r in 0..3usize {
        let y0 = 0.35 + r as f64 * 1.15;
        for i in 0..5usize {
            if r == 2 && i > 2 {
                break;
            }
            let z0 = 2.05 + i as f64 * 0.66;
            let h = 0.55 + ((i + r) % 3) as f64 * 0.13;
            bs.push(b(0.8, y0, z0, 1.06, y0 + h, z0 + 0.46, cs[(i + r * 2) % 6]));
        }
    }
    bs
}

pub fn items() -> Vec<Item> {
    vec![
        Item {
            id: "rug",
            name: "Woven Rug",
            cost: 1,
            boxes: vec![
                b(4.6, 0.0, 5.6, 11.2, 0.12, 9.8, "#3d59a1"),
                b(5.1, 0.12, 6.2, 10.7, 0.17, 9.2, "#7aa2f7"),
                b(6.0, 0.17, 6.9, 9.8, 0.2, 8.5, "#3d59a1"),
            ],
        },
        Item {
            id: "poster",
            name: "Pixel Poster",
            cost: 2,
            boxes: vec![
                b(1.9, 3.4, 0.0, 4.4, 5.9, 0.18, "#3b4261"),
                b(2.15, 3.65, 0.18, 4.15, 5.65, 0.24, "#1a1b26"),
                b(2.55, 3.95, 0.24, 2.8, 4.5, 0.28, "#7aa2f7"),
                b(2.9, 3.95, 0.24, 3.15, 4.95, 0.28, "#7aa2f7"),
                b(3.25, 3.95, 0.24, 3.5, 4.25, 0.28, "#7aa2f7"),
                b(3.7, 5.0, 0.24, 3.95, 5.25, 0.28, "#e0af68"),
            ],
        },
        Item {
            id: "plant",
            name: "Little Plant",
            cost: 3,
            boxes: vec![
                b(9.8, 0.0, 0.8, 11.1, 0.9, 2.0, "#ff9e64"),
                b(9.9, 0.9, 0.9, 11.0, 1.0, 1.9, "#e08a4c"),
                b(10.3, 1.0, 1.3, 10.6, 1.7, 1.6, "#587539"),
                b(9.7, 1.5, 0.9, 10.4, 2.1, 1.5, "#9ece6a"),
                b(10.35, 1.6, 1.4, 11.1, 2.3, 1.95, "#9ece6a"),
                b(10.0, 2.1, 1.15, 10.7, 2.9, 1.75, "#85c46a"),
            ],
        },
        Item {
            id: "lamp",
            name: "Paper Lamp",
            cost: 4,
            boxes: vec![
                b(0.42, 0.0, 0.5, 1.42, 0.2, 1.5, "#565f89"),
                b(0.82, 0.2, 0.9, 1.02, 2.8, 1.1, "#565f89"),
                b(0.22, 2.7, 0.3, 1.62, 3.5, 1.7, "#e0af68"),
                b(0.28, 2.65, 0.36, 1.56, 2.7, 1.64, "#f5d28a"),
            ],
        },
        Item {
            id: "window",
            name: "Night Window",
            cost: 5,
            boxes: vec![
                b(6.2, 2.9, 0.0, 9.9, 5.8, 0.16, "#565f89"),
                b(6.45, 3.15, 0.16, 9.65, 5.55, 0.2, "#1a1b26"),
                b(6.9, 5.0, 0.2, 7.0, 5.1, 0.24, "#c0caf5"),
                b(7.4, 4.1, 0.2, 7.5, 4.2, 0.24, "#c0caf5"),
                b(7.0, 3.5, 0.2, 7.1, 3.6, 0.24, "#c0caf5"),
                b(9.0, 4.5, 0.2, 9.5, 5.1, 0.24, "#e0af68"),
                b(7.95, 3.15, 0.2, 8.08, 5.55, 0.24, "#565f89"),
                b(6.45, 4.3, 0.2, 9.65, 4.43, 0.24, "#565f89"),
            ],
        },
        Item { id: "shelf", name: "Bookshelf", cost: 6, boxes: shelf_boxes() },
        Item {
            id: "bed",
            name: "Low Bed",
            cost: 8,
            boxes: vec![
                b(1.4, 0.0, 7.4, 4.5, 0.55, 11.4, "#3b4261"),
                b(1.5, 0.55, 7.5, 4.4, 1.0, 11.3, "#c0caf5"),
                b(1.75, 1.0, 7.7, 4.15, 1.35, 8.7, "#f7f7ff"),
                b(1.5, 1.0, 9.6, 4.4, 1.3, 11.3, "#7aa2f7"),
            ],
        },
        Item {
            id: "desk",
            name: "Desk",
            cost: 8,
            boxes: vec![
                b(7.0, 2.0, 2.4, 10.4, 2.2, 4.2, "#7a86b8"),
                b(7.1, 0.0, 2.5, 7.35, 2.0, 4.1, "#3b4261"),
                b(10.05, 0.0, 2.5, 10.3, 2.0, 4.1, "#3b4261"),
                b(7.9, 2.2, 2.95, 8.3, 2.6, 3.15, "#565f89"),
                b(7.55, 2.6, 2.75, 8.95, 3.6, 3.0, "#24283b"),
                b(7.65, 2.7, 3.0, 8.85, 3.5, 3.06, "#7dcfff"),
                b(7.3, 2.2, 3.55, 9.2, 2.3, 3.95, "#565f89"),
            ],
        },
        Item {
            id: "cat",
            name: "Sleeping Cat",
            cost: 10,
            boxes: vec![
                b(5.6, 0.0, 6.6, 6.9, 0.55, 7.5, "#ff9e64"),
                b(6.9, 0.25, 6.7, 7.5, 0.85, 7.4, "#ff9e64"),
                b(6.95, 0.85, 6.75, 7.1, 1.0, 6.9, "#ff9e64"),
                b(7.3, 0.85, 6.75, 7.45, 1.0, 6.9, "#ff9e64"),
                b(5.15, 0.0, 6.65, 5.6, 0.3, 6.95, "#ff9e64"),
                b(7.02, 0.56, 7.4, 7.12, 0.67, 7.44, "#16161e"),
                b(7.28, 0.56, 7.4, 7.38, 0.67, 7.44, "#16161e"),
            ],
        },
        Item {
            id: "clock",
            name: "Wall Clock",
            cost: 2,
            boxes: vec![
                b(4.75, 4.85, 0.0, 5.85, 5.95, 0.16, "#3b4261"),
                b(4.95, 5.05, 0.16, 5.65, 5.75, 0.2, "#1a1b26"),
                b(5.27, 5.3, 0.2, 5.33, 5.6, 0.24, "#c0caf5"),
                b(5.27, 5.55, 0.2, 5.55, 5.61, 0.24, "#c0caf5"),
                b(5.3, 5.8, 0.2, 5.45, 5.9, 0.24, "#ff9e64"),
            ],
        },
        Item {
            id: "banner",
            name: "Wall Banner",
            cost: 3,
            boxes: vec![
                b(10.2, 4.6, 0.0, 11.4, 4.7, 0.14, "#565f89"),
                b(10.35, 4.7, 0.0, 10.9, 5.9, 0.12, "#bb9af7"),
                b(10.9, 4.7, 0.0, 11.4, 5.9, 0.12, "#7aa2f7"),
                b(10.45, 4.95, 0.12, 10.8, 5.25, 0.16, "#ff9e64"),
            ],
        },
        Item {
            id: "cushion",
            name: "Floor Cushion",
            cost: 2,
            boxes: vec![
                b(1.1, 0.0, 4.8, 2.7, 0.42, 6.4, "#bb9af7"),
                b(1.35, 0.42, 5.05, 2.45, 0.5, 6.15, "#9d7be0"),
                b(1.2, 0.0, 4.9, 2.6, 0.06, 6.3, "#565f89"),
            ],
        },
        Item {
            id: "record",
            name: "Record Player",
            cost: 4,
            boxes: vec![
                b(10.3, 0.0, 4.2, 11.4, 0.62, 5.4, "#3b4261"),
                b(10.45, 0.62, 4.35, 11.25, 0.68, 5.25, "#24283b"),
                b(10.55, 0.68, 4.5, 11.05, 0.71, 5.05, "#1a1b26"),
                b(10.78, 0.71, 4.75, 10.84, 0.74, 4.85, "#ff9e64"),
                b(10.4, 0.68, 5.1, 10.6, 0.76, 5.25, "#7dcfff"),
            ],
        },
        Item {
            id: "aquarium",
            name: "Fish Tank",
            cost: 6,
            boxes: vec![
                b(4.7, 0.0, 1.6, 6.1, 0.3, 3.2, "#565f89"),
                b(4.8, 0.3, 1.7, 6.0, 1.5, 3.1, "#3d59a1"),
                b(4.95, 0.42, 1.85, 5.85, 1.3, 2.95, "#2e4a7d"),
                b(5.2, 0.85, 2.1, 5.55, 1.1, 2.4, "#ff9e64"),
                b(5.25, 0.45, 2.4, 5.45, 0.75, 2.55, "#9ece6a"),
                b(4.9, 1.5, 1.8, 5.9, 1.56, 3.0, "#7dcfff"),
            ],
        },
        Item {
            id: "tv",
            name: "Retro TV",
            cost: 12,
            boxes: vec![
                b(1.6, 0.0, 0.55, 4.2, 0.7, 1.65, "#3b4261"),
                b(1.75, 0.7, 0.7, 4.05, 0.78, 1.5, "#24283b"),
                b(1.85, 0.78, 0.75, 3.3, 1.65, 1.45, "#565f89"),
                b(2.0, 0.92, 0.85, 3.15, 1.55, 1.1, "#1a1b26"),
                b(2.15, 1.02, 1.1, 3.0, 1.45, 1.14, "#7dcfff"),
                b(3.5, 1.0, 0.95, 3.75, 1.25, 1.25, "#ff9e64"),
                b(3.52, 1.32, 0.95, 3.72, 1.46, 1.25, "#9ece6a"),
            ],
        },
        Item {
            id: "mirror",
            name: "Wall Mirror",
            cost: 3,
            boxes: vec![
                b(0.35, 3.7, 0.0, 1.75, 5.7, 0.14, "#3b4261"),
                b(0.5, 3.85, 0.14, 1.6, 5.55, 0.2, "#7dcfff"),
                b(0.62, 4.0, 0.2, 0.78, 5.4, 0.24, "#c0caf5"),
                b(0.8, 4.6, 0.2, 1.45, 5.3, 0.24, "#3d59a1"),
            ],
        },
        Item {
            id: "robot",
            name: "Toy Robot",
            cost: 5,
            boxes: vec![
                b(6.5, 0.0, 10.2, 7.4, 0.28, 11.1, "#565f89"),
                b(6.65, 0.28, 10.3, 7.25, 1.05, 11.0, "#7aa2f7"),
                b(6.85, 1.05, 10.4, 7.05, 1.5, 10.95, "#c0caf5"),
                b(6.95, 1.2, 10.95, 7.1, 1.32, 10.99, "#1a1b26"),
                b(6.9, 0.6, 10.6, 7.0, 0.9, 10.72, "#ff9e64"),
                b(6.5, 0.75, 10.4, 6.68, 1.0, 10.6, "#bb9af7"),
                b(7.22, 0.75, 10.4, 7.4, 1.0, 10.6, "#bb9af7"),
            ],
        },
        Item {
            id: "piano",
            name: "Tiny Piano",
            cost: 9,
            boxes: vec![
                b(1.5, 0.0, 2.0, 4.3, 0.9, 3.1, "#24283b"),
                b(1.65, 0.9, 2.15, 4.15, 0.98, 2.85, "#3b4261"),
                b(1.75, 0.98, 2.2, 4.05, 1.04, 2.62, "#c0caf5"),
                b(2.0, 0.98, 2.42, 2.14, 1.06, 2.6, "#1a1b26"),
                b(2.55, 0.98, 2.42, 2.69, 1.06, 2.6, "#1a1b26"),
                b(3.1, 0.98, 2.42, 3.24, 1.06, 2.6, "#1a1b26"),
                b(3.65, 0.98, 2.42, 3.79, 1.06, 2.6, "#1a1b26"),
                b(1.5, 0.0, 2.0, 1.6, 0.9, 2.1, "#16161e"),
                b(4.2, 0.0, 2.0, 4.3, 0.9, 2.1, "#16161e"),
            ],
        },
        Item {
            id: "pendant",
            name: "Hanging Lantern",
            cost: 4,
            boxes: vec![
                b(5.9, 6.2, 6.2, 6.0, 7.0, 6.3, "#565f89"),
                b(5.5, 5.2, 5.8, 6.4, 6.2, 6.7, "#e0af68"),
                b(5.7, 5.3, 6.0, 5.85, 6.1, 6.5, "#f5d28a"),
                b(5.5, 5.1, 5.8, 6.4, 5.2, 6.7, "#b98a2e"),
            ],
        },
        Item {
            id: "palm",
            name: "Tall Palm",
            cost: 7,
            boxes: vec![
                b(11.1, 0.0, 10.3, 11.8, 0.42, 11.3, "#565f89"),
                b(11.36, 0.42, 10.7, 11.58, 1.9, 10.95, "#9ece6a"),
                b(11.22, 1.9, 10.55, 11.72, 2.05, 11.1, "#7aa2f7"),
                b(10.9, 2.05, 10.72, 11.35, 2.2, 10.98, "#9ece6a"),
                b(11.58, 2.05, 10.72, 11.95, 2.2, 10.98, "#9ece6a"),
                b(11.25, 2.2, 10.35, 11.68, 2.3, 10.7, "#9ece6a"),
            ],
        },
    ]
}

pub fn item_cost(id: &str) -> Option<i64> {
    items().iter().find(|i| i.id == id).map(|i| i.cost)
}

// ---------------------------------------------------------------- commands

pub fn default_state() -> State {
    State::default()
}

pub fn demo_state(day: &str) -> State {
    let mut st = State::default();
    st.seq = 4;
    st.coins = 3;
    st.owned = vec!["rug".into(), "poster".into()];
    st.effort.insert(day.to_string(), 1);
    st.onboarded = true;
    st.tasks = vec![
        Task {
            id: "t1".into(),
            title: "Finish the portfolio cover".into(),
            why: "It gets me the internship".into(),
            when: "after lunch, at my desk".into(),
            steps: vec![
                Step { text: "Open the file".into(), done: true },
                Step { text: "Pick 3 covers".into(), done: false },
                Step { text: "Export PNG".into(), done: false },
            ],
            done: false,
            day: String::new(),
            created: day.to_string(),
            at: String::new(),
            due: String::new(),
        },
        Task {
            id: "t2".into(),
            title: "Read one page of the Go book".into(),
            why: "One page a day adds up".into(),
            when: "on the bus".into(),
            steps: vec![],
            done: false,
            day: String::new(),
            created: day.to_string(),
            at: String::new(),
            due: String::new(),
        },
        Task {
            id: "t3".into(),
            title: "Walk for 10 minutes".into(),
            why: String::new(),
            when: String::new(),
            steps: vec![],
            done: false,
            day: String::new(),
            created: day.to_string(),
            at: String::new(),
            due: String::new(),
        },
    ];
    st.cards = vec![Card {
        id: "c1".into(),
        q: "Motivation = ? (TMT)".into(),
        a: "Expectancy × Value / (Impulsiveness × Delay)".into(),
        stage: 0,
        due: day.to_string(),
    }];
    st.current = "t1".into();
    st
}

fn settle_med(st: &mut State, now: i64, events: &mut Vec<Value>) {
    if let Some(m) = st.med.clone() {
        let total = m.minutes * 60000;
        let elapsed = (now - m.start_at).clamp(0, total);
        let earned = elapsed / (CALM_COIN_MIN * 60000);
        if earned > m.given {
            let gain = earned - m.given;
            st.coins += gain;
            if let Some(mm) = st.med.as_mut() {
                mm.given = earned;
            }
            events.push(json!({"type": "coin", "n": gain, "reason": "calm"}));
        }
        if now - m.start_at >= total {
            st.med = None;
            events.push(json!({"type": "medDone"}));
        }
    }
}

/// Apply one command. Returns events describing what changed.
/// Turn every ripe crop into coins at the calm rate (floor(minutes / 10)),
/// clear the field and count what was harvested. Dead crops pay nothing.
pub fn do_harvest(st: &mut State) -> Vec<Value> {
    let mut events: Vec<Value> = vec![];
    if st.crops.is_empty() {
        events.push(json!({"type": "error", "message": "field empty"}));
        return events;
    }
    let mut coins: i64 = 0;
    let mut ripe: i64 = 0;
    for c in &st.crops {
        if !c.dead {
            let g = c.minutes / CALM_COIN_MIN;
            if g > 0 {
                coins += g;
                ripe += 1;
            }
        }
    }
    st.coins += coins;
    st.harvested += ripe;
    st.crops.clear();
    events.push(json!({"type": "harvest", "coins": coins, "crops": ripe}));
    events
}

pub fn dispatch(st: &mut State, cmd: &Value) -> Vec<Value> {
    let mut events: Vec<Value> = vec![];
    let kind = cmd.get("type").and_then(Value::as_str).unwrap_or("");
    let day = cmd.get("day").and_then(Value::as_str).unwrap_or("").to_string();
    let now = cmd.get("now").and_then(Value::as_i64).unwrap_or(0);

    match kind {
        "addTask" => {
            let title = cmd.get("title").and_then(Value::as_str).unwrap_or("").trim().to_string();
            if !title.is_empty() {
                st.seq += 1;
                let id = format!("t{}", st.seq);
                st.tasks.push(Task {
                    id: id.clone(),
                    title,
                    why: cmd.get("why").and_then(Value::as_str).unwrap_or("").to_string(),
                    when: cmd.get("when").and_then(Value::as_str).unwrap_or("").to_string(),
                    steps: vec![],
                    done: false,
                    day: String::new(),
                    created: day.clone(),
                    at: cmd.get("at").and_then(Value::as_str).unwrap_or("").trim().to_string(),
                    due: cmd.get("due").and_then(Value::as_str).unwrap_or("").trim().to_string(),
                });
                if st.current.is_empty() {
                    st.current = id;
                }
                events.push(json!({"type": "taskAdded"}));
            }
        }
        "complete" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            if let Some(t) = st.tasks.iter_mut().find(|t| t.id == id) {
                if !t.done {
                    t.done = true;
                    t.day = day.clone();
                    st.coins += 1;
                    *st.effort.entry(day.clone()).or_insert(0) += 1;
                    events.push(json!({"type": "coin", "n": 1, "reason": "task"}));
                    events.push(json!({"type": "taskDone", "id": id}));
                }
            }
        }
        "deleteTask" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            st.tasks.retain(|t| t.id != id);
            if st.current == id {
                st.current = st.tasks.iter().find(|t| !t.done).map(|t| t.id.clone()).unwrap_or_default();
            }
        }
        "setDue" => {
            // due date "YYYY-MM-DD" (empty clears it). Loose validation: 10 chars, digits and dashes.
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let due = cmd.get("due").and_then(Value::as_str).unwrap_or("").trim().to_string();
            let ok = due.is_empty()
                || (due.len() == 10
                    && due.chars().enumerate().all(|(i, c)| {
                        if i == 4 || i == 7 { c == '-' } else { c.is_ascii_digit() }
                    }));
            if ok {
                if let Some(t) = st.tasks.iter_mut().find(|t| t.id == id) {
                    t.due = due;
                    events.push(json!({"type": "dueSet", "id": id}));
                }
            }
        }
        "setAt" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let at = cmd.get("at").and_then(Value::as_str).unwrap_or("").trim().to_string();
            let ok = at.is_empty()
                || (at.len() == 5
                    && at.chars().enumerate().all(|(i, c)| {
                        if i == 2 { c == ':' } else { c.is_ascii_digit() }
                    }));
            if ok {
                if let Some(t) = st.tasks.iter_mut().find(|t| t.id == id) {
                    t.at = at;
                    events.push(json!({"type": "atSet", "id": id}));
                }
            }
        }
        "addStep" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let text = cmd.get("text").and_then(Value::as_str).unwrap_or("").trim().to_string();
            if !text.is_empty() {
                if let Some(t) = st.tasks.iter_mut().find(|t| t.id == id) {
                    t.steps.push(Step { text, done: false });
                    events.push(json!({"type": "stepAdded"}));
                }
            }
        }
        "toggleStep" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let idx = cmd.get("index").and_then(Value::as_u64).unwrap_or(0) as usize;
            if let Some(t) = st.tasks.iter_mut().find(|t| t.id == id) {
                if let Some(s) = t.steps.get_mut(idx) {
                    s.done = !s.done;
                }
            }
        }
        "logEffort" => {
            if !day.is_empty() {
                *st.effort.entry(day.clone()).or_insert(0) += 1;
                events.push(json!({"type": "effort"}));
            }
        }
        "buyItem" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            if let Some(cost) = item_cost(id) {
                if st.owned.iter().any(|o| o == id) {
                    events.push(json!({"type": "error", "message": "already owned"}));
                } else if st.coins < cost {
                    events.push(json!({"type": "error", "message": "not enough coins"}));
                } else {
                    st.coins -= cost;
                    st.owned.push(id.to_string());
                    events.push(json!({"type": "bought", "id": id}));
                }
            }
        }
        "startMed" => {
            let minutes = cmd.get("minutes").and_then(Value::as_i64).unwrap_or(st.calm_min).clamp(5, 120);
            st.med = Some(Med { start_at: now, minutes, given: 0 });
            events.push(json!({"type": "medStarted"}));
        }
        "medTick" => settle_med(st, now, &mut events),
        "stopMed" => {
            settle_med(st, now, &mut events);
            if st.med.is_some() {
                st.med = None;
                events.push(json!({"type": "medStopped"}));
            }
        }
        "addCard" => {
            let q = cmd.get("q").and_then(Value::as_str).unwrap_or("").trim().to_string();
            let a = cmd.get("a").and_then(Value::as_str).unwrap_or("").trim().to_string();
            if !q.is_empty() && !a.is_empty() {
                st.seq += 1;
                st.cards.push(Card {
                    id: format!("c{}", st.seq),
                    q,
                    a,
                    stage: 0,
                    due: day.clone(),
                });
            }
        }
        "reviewCard" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let got = cmd.get("got").and_then(Value::as_bool).unwrap_or(true);
            if let Some(c) = st.cards.iter_mut().find(|c| c.id == id) {
                if got {
                    c.stage = (c.stage + 1).min(INTERVALS.len());
                    c.due = add_days(&day, INTERVALS[c.stage.saturating_sub(1) as usize]);
                } else {
                    c.stage = 0;
                    c.due = add_days(&day, 1);
                }
                events.push(json!({"type": "reviewed", "got": got}));
            }
        }
        "setTheme" => {
            let t = cmd.get("theme").and_then(Value::as_str).unwrap_or("");
            if THEMES.contains(&t) {
                st.theme = t.to_string();
            }
        }
        "setLang" => {
            let l = cmd.get("lang").and_then(Value::as_str).unwrap_or("");
            if l == "zh" || l == "en" {
                st.lang = l.to_string();
            }
        }
        "addCrop" => {
            // A finished focus session plants a crop in the farm. No coins yet:
            // crops are paid out by `harvest` at the calm rate (10 minutes = 1 coin).
            // When the field is full, the ripe crops are harvested first.
            if st.crops.len() >= FIELD_PLOTS {
                events.extend(do_harvest(st));
            }
            let dead = cmd.get("dead").and_then(Value::as_bool).unwrap_or(false);
            let minutes = cmd.get("minutes").and_then(Value::as_i64).unwrap_or(0).max(0);
            st.seq += 1;
            st.crops.push(Crop {
                id: format!("k{}", st.seq),
                day: day.clone(),
                minutes,
                dead,
            });
            events.push(json!({"type": "cropPlanted", "dead": dead, "minutes": minutes}));
        }
        "harvest" => {
            events.extend(do_harvest(st));
        }
        "setBg" => {
            let b = cmd.get("bg").and_then(Value::as_str).unwrap_or("");
            if BACKGROUNDS.contains(&b) {
                st.bg = b.to_string();
            }
        }
        "setRoomScene" => {
            let sc = cmd.get("scene").and_then(Value::as_str).unwrap_or("");
            if ROOM_SCENES.contains(&sc) {
                st.room_scene = sc.to_string();
            }
        }
        "setTint" => {
            let id = cmd.get("id").and_then(Value::as_str).unwrap_or("");
            let tint = cmd.get("tint").and_then(Value::as_i64).unwrap_or(0).clamp(0, TINTS - 1);
            if st.owned.iter().any(|o| o == id) {
                if tint == 0 {
                    st.tints.remove(id);
                } else {
                    st.tints.insert(id.to_string(), tint);
                }
                events.push(json!({"type": "tint", "id": id, "tint": tint}));
            }
        }
        "setKeepAlive" => {
            st.keep_alive = cmd.get("on").and_then(Value::as_bool).unwrap_or(true);
        }
        "setOnboarded" => {
            st.onboarded = cmd.get("on").and_then(Value::as_bool).unwrap_or(true);
        }
        "setSfx" => {
            st.sfx = cmd.get("on").and_then(Value::as_bool).unwrap_or(true);
        }
        "setHaptics" => {
            st.haptics = cmd.get("on").and_then(Value::as_bool).unwrap_or(true);
        }
        "setCalmMin" => {
            let m = cmd.get("minutes").and_then(Value::as_i64).unwrap_or(20);
            st.calm_min = m.clamp(10, 90);
        }
        _ => {}
    }
    if now > 0 {
        st.updated_at = now;
    }
    events
}

// ---------------------------------------------------------------- C ABI

fn to_c(s: String) -> *mut c_char {
    match CString::new(s) {
        Ok(c) => c.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

fn from_c<'a>(p: *const c_char) -> &'a str {
    if p.is_null() {
        return "";
    }
    unsafe { CStr::from_ptr(p).to_str().unwrap_or("") }
}

#[no_mangle]
pub extern "C" fn pixodo_new() -> *mut c_char {
    to_c(serde_json::to_string(&default_state()).unwrap_or_default())
}

#[no_mangle]
pub extern "C" fn pixodo_demo(day: *const c_char) -> *mut c_char {
    let st = demo_state(from_c(day));
    to_c(serde_json::to_string(&st).unwrap_or_default())
}

#[no_mangle]
pub extern "C" fn pixodo_dispatch(state_json: *const c_char, cmd_json: *const c_char) -> *mut c_char {
    let mut st: State = serde_json::from_str(from_c(state_json)).unwrap_or_default();
    let cmd: Value = serde_json::from_str(from_c(cmd_json)).unwrap_or(Value::Null);
    let events = dispatch(&mut st, &cmd);
    let out = json!({"state": st, "events": events});
    to_c(out.to_string())
}

#[no_mangle]
pub extern "C" fn pixodo_catalog() -> *mut c_char {
    let items = items();
    let out = json!({
        "room": {"w": 12.0, "d": 12.0, "h": 7.0},
        "calmCoinMin": CALM_COIN_MIN,
        "fieldPlots": FIELD_PLOTS,
        "themes": THEMES,
        "backgrounds": BACKGROUNDS,
        "roomScenes": ROOM_SCENES,
        "tints": TINTS,
        "items": items
    });
    to_c(out.to_string())
}

#[no_mangle]
pub extern "C" fn pixodo_free(p: *mut c_char) {
    if !p.is_null() {
        unsafe { drop(CString::from_raw(p)) }
    }

}

// ---------------------------------------------------------------- tests

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn completing_a_task_pays_one_coin_and_an_effort_block() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"addTask","title":"write the cover letter","day":"2026-12-22"}));
        let id = st.tasks[0].id.clone();
        let ev = dispatch(&mut st, &json!({"type":"complete","id":id,"day":"2026-12-22"}));
        assert_eq!(st.coins, 1);
        assert_eq!(st.effort.get("2026-12-22"), Some(&1));
        assert!(ev.iter().any(|e| e["type"] == "coin"));
        // completing twice must not pay twice
        dispatch(&mut st, &json!({"type":"complete","id":id,"day":"2026-12-22"}));
        assert_eq!(st.coins, 1);
    }

    #[test]
    fn buying_costs_coins_and_blocks_duplicates() {
        let mut st = State::default();
        st.coins = 5;
        dispatch(&mut st, &json!({"type":"buyItem","id":"plant"}));
        assert_eq!(st.coins, 2);
        assert!(st.owned.contains(&"plant".to_string()));
        dispatch(&mut st, &json!({"type":"buyItem","id":"plant"}));
        assert_eq!(st.coins, 2);
        dispatch(&mut st, &json!({"type":"buyItem","id":"cat"}));
        assert!(!st.owned.contains(&"cat".to_string()), "cannot afford the cat");
    }

    #[test]
    fn calm_drops_one_coin_every_ten_minutes() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"startMed","minutes":30,"now":0}));
        dispatch(&mut st, &json!({"type":"medTick","now": 9*60*1000}));
        assert_eq!(st.coins, 0);
        dispatch(&mut st, &json!({"type":"medTick","now": 10*60*1000}));
        assert_eq!(st.coins, 1);
        dispatch(&mut st, &json!({"type":"medTick","now": 25*60*1000}));
        assert_eq!(st.coins, 2);
        dispatch(&mut st, &json!({"type":"medTick","now": 30*60*1000}));
        assert_eq!(st.coins, 3);
        assert!(st.med.is_none(), "session ends at 30 minutes");
    }

    #[test]
    fn stopping_early_keeps_coins_already_dropped() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"startMed","minutes":30,"now":0}));
        dispatch(&mut st, &json!({"type":"stopMed","now": 12*60*1000}));
        assert_eq!(st.coins, 1);
        assert!(st.med.is_none());
    }

    #[test]
    fn recall_widens_the_interval_on_success() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"addCard","q":"q","a":"a","day":"2026-12-22"}));
        let id = st.cards[0].id.clone();
        dispatch(&mut st, &json!({"type":"reviewCard","id":id,"got":true,"day":"2026-12-22"}));
        assert_eq!(st.cards[0].due, "2026-12-23");
        dispatch(&mut st, &json!({"type":"reviewCard","id":id,"got":true,"day":"2026-12-23"}));
        assert_eq!(st.cards[0].due, "2026-12-26");
        dispatch(&mut st, &json!({"type":"reviewCard","id":id,"got":false,"day":"2026-12-26"}));
        assert_eq!(st.cards[0].due, "2026-12-27");
    }

    #[test]
    fn add_days_crosses_month_and_year_edges() {
        assert_eq!(add_days("2026-12-30", 3), "2027-01-02");
        assert_eq!(add_days("2026-02-28", 1), "2026-03-01");
        assert_eq!(add_days("2024-02-28", 1), "2024-02-29");
    }

    #[test]
    fn steps_can_be_added_and_toggled() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"addTask","title":"cover","day":"2026-12-22"}));
        let id = st.tasks[0].id.clone();
        dispatch(&mut st, &json!({"type":"addStep","id":id,"text":"open the file"}));
        assert_eq!(st.tasks[0].steps.len(), 1);
        dispatch(&mut st, &json!({"type":"toggleStep","id":id,"index":0}));
        assert!(st.tasks[0].steps[0].done);
    }

    #[test]
    fn catalog_has_nine_items_and_theme_guard_works() {
        assert_eq!(items().len(), 20);
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"setTheme","theme":"cinnabar"}));
        assert_eq!(st.theme, "cinnabar");
        dispatch(&mut st, &json!({"type":"setTheme","theme":"dosblue"}));
        assert_eq!(st.theme, "dosblue");
        dispatch(&mut st, &json!({"type":"setTheme","theme":"nope"}));
        assert_eq!(st.theme, "dosblue");
        dispatch(&mut st, &json!({"type":"setLang","lang":"zh"}));
        assert_eq!(st.lang, "zh");
        dispatch(&mut st, &json!({"type":"setLang","lang":"fr"}));
        assert_eq!(st.lang, "zh");
    }

    #[test]
    fn sound_and_haptics_default_on_and_can_be_toggled() {
        let mut st = State::default();
        assert!(st.sfx && st.haptics, "defaults are on");
        // old saved states without the fields also come back on
        let old: State = serde_json::from_str(r#"{"tasks":[],"coins":2,"owned":[],"effort":{},"cards":[],"med":null,"theme":"night","calmMin":20,"seq":0,"current":"","lang":"en"}"#).unwrap();
        assert!(old.sfx && old.haptics, "serde defaults are on");
        dispatch(&mut st, &json!({"type":"setSfx","on":false}));
        assert!(!st.sfx && st.haptics);
        dispatch(&mut st, &json!({"type":"setHaptics","on":false}));
        assert!(!st.haptics);
        dispatch(&mut st, &json!({"type":"setSfx","on":true}));
        assert!(st.sfx);
        // round-trips through JSON (that is how Dart persists it)
        let s = serde_json::to_string(&st).unwrap();
        assert!(s.contains("\"sfx\":true"));
        assert!(s.contains("\"haptics\":false"));
    }

    #[test]
    fn task_reminder_time_is_kept_and_onboarding_defaults_off() {
        let mut st = State::default();
        assert!(st.onboarded == false);
        dispatch(&mut st, &json!({"type":"addTask","title":"call mum","day":"2026-12-22","at":"18:30"}));
        assert_eq!(st.tasks[0].at, "18:30");
        dispatch(&mut st, &json!({"type":"addTask","title":"no time","day":"2026-12-22"}));
        assert_eq!(st.tasks[1].at, "");
        dispatch(&mut st, &json!({"type":"setOnboarded","on":true}));
        assert!(st.onboarded);
        // old saved state (no at / onboarded) still loads
        let old: State = serde_json::from_str(r#"{"tasks":[{"id":"t1","title":"x","why":"","when":"","steps":[],"done":false,"day":"","created":""}],"coins":0,"owned":[],"effort":{},"cards":[],"med":null,"theme":"night","calmMin":20,"seq":1,"current":"","lang":"en"}"#).unwrap();
        assert_eq!(old.tasks[0].at, "");
        assert!(!old.onboarded);
    }

    #[test]
    fn crops_are_paid_by_harvest_at_the_calm_rate_and_the_field_auto_harvests_when_full() {
        let mut st = State::default();
        assert_eq!(st.bg, "hills");
        // planting pays nothing yet
        dispatch(&mut st, &json!({"type":"addCrop","minutes":25,"day":"2026-12-22"}));
        assert_eq!(st.coins, 0);
        assert_eq!(st.crops.len(), 1);
        assert!(!st.crops[0].dead);
        // harvest: 25 min -> 2 coins, same as calm (10 min = 1 coin)
        let ev = dispatch(&mut st, &json!({"type":"harvest"}));
        assert_eq!(st.coins, 2);
        assert_eq!(st.crops.len(), 0);
        assert_eq!(st.harvested, 1);
        assert!(ev.iter().any(|e| e["type"] == "harvest" && e["coins"] == 2));
        // empty field is a no-op
        let ev = dispatch(&mut st, &json!({"type":"harvest"}));
        assert!(ev.iter().any(|e| e["type"] == "error"));
        assert_eq!(st.coins, 2);
        // a wilted crop is recorded but pays nothing
        dispatch(&mut st, &json!({"type":"addCrop","minutes":40,"day":"2026-12-22","dead":true}));
        dispatch(&mut st, &json!({"type":"harvest"}));
        assert_eq!(st.coins, 2);
        assert_eq!(st.crops.len(), 0);
        // 10 min -> 1 coin, 5 min -> 0 coins
        dispatch(&mut st, &json!({"type":"addCrop","minutes":10,"day":"2026-12-22"}));
        dispatch(&mut st, &json!({"type":"addCrop","minutes":5,"day":"2026-12-22"}));
        dispatch(&mut st, &json!({"type":"harvest"}));
        assert_eq!(st.coins, 3);
        // fill the field: the 12th crop goes in, the 13th harvests first
        for _ in 0..FIELD_PLOTS {
            dispatch(&mut st, &json!({"type":"addCrop","minutes":10,"day":"2026-12-22"}));
        }
        assert_eq!(st.crops.len(), FIELD_PLOTS);
        assert_eq!(st.coins, 3);
        let ev = dispatch(&mut st, &json!({"type":"addCrop","minutes":30,"day":"2026-12-22"}));
        assert!(ev.iter().any(|e| e["type"] == "harvest"));
        assert_eq!(st.coins, 3 + FIELD_PLOTS as i64);
        assert_eq!(st.crops.len(), 1);
        // the last crop is a 30-minute one: harvest it for 3 more
        dispatch(&mut st, &json!({"type":"harvest"}));
        assert_eq!(st.coins, 3 + FIELD_PLOTS as i64 + 3);
        // backgrounds are guarded
        dispatch(&mut st, &json!({"type":"setBg","bg":"sea"}));
        assert_eq!(st.bg, "sea");
        dispatch(&mut st, &json!({"type":"setBg","bg":"nope"}));
        assert_eq!(st.bg, "sea");
    }

    #[test]
    fn room_scene_and_tints_are_guarded_and_default_off() {
        let mut st = State::default();
        assert_eq!(st.room_scene, "night");
        assert!(st.tints.is_empty());
        dispatch(&mut st, &json!({"type":"setRoomScene","scene":"dusk"}));
        assert_eq!(st.room_scene, "dusk");
        dispatch(&mut st, &json!({"type":"setRoomScene","scene":"nope"}));
        assert_eq!(st.room_scene, "dusk");

        // tint only applies to owned items and is clamped
        dispatch(&mut st, &json!({"type":"setTint","id":"rug","tint":2}));
        assert!(st.tints.is_empty());
        st.coins = 100;
        dispatch(&mut st, &json!({"type":"buyItem","id":"rug"}));
        dispatch(&mut st, &json!({"type":"setTint","id":"rug","tint":99}));
        assert_eq!(st.tints.get("rug").copied(), Some(TINTS - 1));
        // 0 = original colourway: the entry is removed
        dispatch(&mut st, &json!({"type":"setTint","id":"rug","tint":0}));
        assert!(!st.tints.contains_key("rug"));
        // old saved state (no roomScene / tints) still loads
        let old: State = serde_json::from_str(r#"{"tasks":[],"coins":0,"owned":[],"effort":{},"cards":[],"med":null,"theme":"night","calmMin":20,"seq":0,"current":"","lang":"en"}"#).unwrap();
        assert_eq!(old.room_scene, "night");
        assert!(old.tints.is_empty());
    }

    #[test]
    fn due_date_and_reminder_time_can_be_set_and_validated() {
        let mut st = State::default();
        dispatch(&mut st, &json!({"type":"addTask","title":"pay rent","day":"2026-12-22","due":"2026-12-25","at":"09:30"}));
        assert_eq!(st.tasks[0].due, "2026-12-25");
        assert_eq!(st.tasks[0].at, "09:30");
        let id = st.tasks[0].id.clone();
        dispatch(&mut st, &json!({"type":"setDue","id":id,"due":"2026-12-31"}));
        assert_eq!(st.tasks[0].due, "2026-12-31");
        // malformed values are ignored
        dispatch(&mut st, &json!({"type":"setDue","id":id,"due":"2026/12/31"}));
        assert_eq!(st.tasks[0].due, "2026-12-31");
        dispatch(&mut st, &json!({"type":"setAt","id":id,"at":"7:5"}));
        assert_eq!(st.tasks[0].at, "09:30");
        dispatch(&mut st, &json!({"type":"setAt","id":id,"at":"18:00"}));
        assert_eq!(st.tasks[0].at, "18:00");
        // empty clears
        dispatch(&mut st, &json!({"type":"setDue","id":id,"due":""}));
        assert_eq!(st.tasks[0].due, "");
        // old saved state (no due / keepAlive) still loads
        let old: State = serde_json::from_str(r#"{"tasks":[{"id":"t1","title":"x","why":"","when":"","steps":[],"done":false,"day":"","created":"","at":"08:00"}],"coins":0,"owned":[],"effort":{},"cards":[],"med":null,"theme":"night","calmMin":20,"seq":1,"current":"","lang":"en"}"#).unwrap();
        assert_eq!(old.tasks[0].due, "");
        assert!(old.keep_alive);
    }

    #[test]
    fn keep_alive_defaults_on_and_can_be_toggled() {
        let mut st = State::default();
        assert!(st.keep_alive);
        dispatch(&mut st, &json!({"type":"setKeepAlive","on":false}));
        assert!(!st.keep_alive);
        dispatch(&mut st, &json!({"type":"setKeepAlive","on":true}));
        assert!(st.keep_alive);
    }

    #[test]
    fn every_dispatch_touches_updated_at_for_sync() {
        let mut st = State::default();
        assert_eq!(st.updated_at, 0);
        dispatch(&mut st, &json!({"type":"addTask","title":"x","day":"2026-12-22","now":1000}));
        assert_eq!(st.updated_at, 1000);
        dispatch(&mut st, &json!({"type":"setTheme","theme":"moss","now":2500}));
        assert_eq!(st.updated_at, 2500);
        // old saved state without the field still loads
        let old: State = serde_json::from_str(r#"{"tasks":[],"coins":0,"owned":[],"effort":{},"cards":[],"med":null,"theme":"night","calmMin":20,"seq":0,"current":"","lang":"en"}"#).unwrap();
        assert_eq!(old.updated_at, 0);
        assert_eq!(old.harvested, 0);
    }
}
