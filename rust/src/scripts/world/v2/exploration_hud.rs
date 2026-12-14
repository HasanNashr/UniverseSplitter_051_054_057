use godot::prelude::*;

/// Port of `scripts/world/v2/exploration_hud.gd`: the authored exploration HUD.
///
/// The script stays a node (it extends `scripts/world/hud.gd`, binds the scene
/// tree, tweens and signals). This helper owns the pure decisions: the
/// responsive layout metrics, the quest/prompt/dialogue text plans, the minimap
/// caption, the toast fade alpha and the coordinate readout.
///
/// The @export values stay in GDScript and are passed in; TILE (16 px) is
/// mirrored here as a private value.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvExplorationHud {
    base: Base<RefCounted>,
}

const TILE: f64 = 16.0;
const TOUCH_WINDOW_WIDTH: i32 = 600;
const PROMPT_CARD_MAX_WIDTH: f64 = 448.0;

/// GDScript `str(value)`.
fn variant_str(value: &Variant) -> String {
    value.stringify().to_string()
}

fn dict_str(data: &Dictionary<Variant, Variant>, key: &str) -> String {
    data.get(key).map(|v| variant_str(&v)).unwrap_or_default()
}

#[godot_api]
impl VvExplorationHud {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Metrics for the authored branch of `apply_layout`.
    #[func]
    fn layout_plan(
        view_size: Vector2,
        compact_breakpoint: f64,
        narrow_breakpoint: f64,
        desktop_quest_width: f64,
        map_min_width: f64,
        touchscreen_available: bool,
        window_size: Vector2i,
        compact_prompt_bottom: f64,
    ) -> Dictionary<Variant, Variant> {
        let width = view_size.x as f64;
        let compact = width < compact_breakpoint;
        let narrow = width < narrow_breakpoint;
        let touch = touchscreen_available || window_size.x < TOUCH_WINDOW_WIDTH;
        let padding = if compact { 8.0 } else { 16.0 };
        let map_budget = map_min_width + 16.0;
        let quest_width = desktop_quest_width.min(
            (width - padding * 2.0 - map_budget - 16.0).max(0.0),
        );
        let prompt_bottom = if touch { -compact_prompt_bottom } else { -24.0 };
        let mut out = Dictionary::new();
        out.insert("compact", &compact.to_variant());
        out.insert("narrow", &narrow.to_variant());
        out.insert("touch", &touch.to_variant());
        out.insert("padding", &padding.to_variant());
        out.insert("quest_width", &quest_width.to_variant());
        out.insert(
            "region_font_size",
            &(if compact { 16i64 } else { 19i64 }).to_variant(),
        );
        out.insert(
            "objective_max_lines",
            &(if narrow { 3i64 } else { -1i64 }).to_variant(),
        );
        out.insert("trim", &narrow.to_variant());
        out.insert(
            "side_max_lines",
            &(if narrow { 2i64 } else { -1i64 }).to_variant(),
        );
        out.insert("prompt_bottom", &prompt_bottom.to_variant());
        out.insert("prompt_top", &(prompt_bottom - 84.0).to_variant());
        out.insert(
            "prompt_card_width",
            &PROMPT_CARD_MAX_WIDTH
                .min((view_size.x as f64 - 40.0).max(0.0))
                .to_variant(),
        );
        out
    }

    /// Strings and visibility of `_present_quest_text`.
    #[func]
    fn quest_text(
        narrow: bool,
        full_title: GString,
        compact_title: GString,
        full_objective: GString,
        target_label: GString,
        target_place: GString,
    ) -> Dictionary<Variant, Variant> {
        let label = target_label.to_string();
        let place = target_place.to_string();
        let short_target = narrow && !label.is_empty();
        let direction = if label.is_empty() {
            String::new()
        } else {
            format!("{}  ·  {}", label, place)
        };
        let mut out = Dictionary::new();
        out.insert(
            "title",
            &(if narrow {
                compact_title.clone()
            } else {
                full_title.clone()
            })
            .to_variant(),
        );
        out.insert(
            "objective",
            &(if short_target {
                GString::from(format!("{}\n{}", label, place).as_str())
            } else {
                full_objective.clone()
            })
            .to_variant(),
        );
        out.insert("tooltip", &full_objective.to_variant());
        out.insert(
            "direction",
            &GString::from(direction.as_str()).to_variant(),
        );
        out.insert(
            "direction_visible",
            &(!narrow && !direction.is_empty()).to_variant(),
        );
        out
    }

    /// Everything `_refresh_dialogue` writes, or visible=false.
    #[func]
    fn dialogue_plan(
        active: bool,
        pages: Array<Variant>,
        index: i64,
        speaker: GString,
        touch: bool,
    ) -> Dictionary<Variant, Variant> {
        let count = pages.len() as i64;
        let visible = active && count > 0;
        let mut out = Dictionary::new();
        out.insert("visible", &visible.to_variant());
        if !visible {
            out.insert("speaker", &GString::new().to_variant());
            out.insert("text", &GString::new().to_variant());
            out.insert("hint", &GString::new().to_variant());
            return out;
        }
        let clamped = index.clamp(0, count - 1) as usize;
        let text = pages
            .get(clamped)
            .map(|v| variant_str(&v))
            .unwrap_or_default();
        let key = if touch { "A" } else { "E / Spasi" };
        let hint = format!("{}  ·  Lanjut ({}/{})", key, clamped + 1, count);
        out.insert("speaker", &speaker.to_variant());
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert("hint", &GString::from(hint.as_str()).to_variant());
        out
    }

    /// Text/visibility/animation decisions of `_refresh_prompt`.
    #[func]
    fn prompt_plan(
        context: Dictionary<Variant, Variant>,
        touch: bool,
        dialogue_active: bool,
        battle_active: bool,
        prompt_visible: bool,
        reduced_motion: bool,
        fade_seconds: f64,
    ) -> Dictionary<Variant, Variant> {
        let action = dict_str(&context, "action");
        let mut key = dict_str(&context, "key");
        let object_name = dict_str(&context, "name");
        let alternate = dict_str(&context, "alternate");
        let available = !action.is_empty() && !dialogue_active && !battle_active;
        let mut out = Dictionary::new();
        out.insert("available", &available.to_variant());
        if !available {
            out.insert("show", &false.to_variant());
            out.insert("text", &GString::new().to_variant());
            out.insert("alternate", &GString::new().to_variant());
            out.insert("alternate_visible", &false.to_variant());
            out.insert("animate", &false.to_variant());
            out.insert("alpha", &1.0f64.to_variant());
            return out;
        }
        if touch && key == "E" {
            key = "A".to_string();
        }
        let caption = if object_name.is_empty() {
            action.clone()
        } else {
            format!("{} · {}", action, object_name)
        };
        let text = if key.is_empty() {
            caption
        } else {
            format!("[{}]  {}", key, caption)
        };
        let show = !prompt_visible;
        let animate = show && !reduced_motion && fade_seconds > 0.0;
        out.insert("show", &show.to_variant());
        out.insert("text", &GString::from(text.as_str()).to_variant());
        out.insert("alternate", &GString::from(alternate.as_str()).to_variant());
        out.insert("alternate_visible", &(!alternate.is_empty()).to_variant());
        out.insert("animate", &animate.to_variant());
        out.insert("alpha", &1.0f64.to_variant());
        out
    }

    /// `_map_toggle.text` in `_update_minimap_caption`.
    #[func]
    fn minimap_caption(narrow: bool, expanded: bool) -> GString {
        let label = if narrow { "Peta" } else { "Peta kecil" };
        let suffix = if expanded { "  −" } else { "  +" };
        GString::from(format!("{}{}", label, suffix).as_str())
    }

    /// Remaining toast time and its alpha for one `_process` tick.
    #[func]
    fn toast_alpha(
        time_left: f64,
        delta: f64,
        fade_seconds: f64,
        reduced_motion: bool,
    ) -> Dictionary<Variant, Variant> {
        let remaining = (time_left - delta).max(0.0);
        let alpha = if reduced_motion {
            if remaining > 0.0 {
                1.0
            } else {
                0.0
            }
        } else {
            (remaining / fade_seconds.max(0.001)).clamp(0.0, 1.0)
        };
        let mut out = Dictionary::new();
        out.insert("time_left", &remaining.to_variant());
        out.insert("alpha", &alpha.to_variant());
        out
    }

    /// `"Posisi: (%d, %d)"` from the player center in pixels.
    #[func]
    fn coords_text(center: Vector2) -> GString {
        let x = (center.x as f64 / TILE).floor() as i64;
        let y = (center.y as f64 / TILE).floor() as i64;
        GString::from(format!("Posisi: ({}, {})", x, y).as_str())
    }

    /// Side-quest label visibility (`stage > 0 and stage < 3 and text != ""`).
    #[func]
    fn side_visible(stage: i64, text: GString) -> bool {
        stage > 0 && stage < 3 && !text.to_string().is_empty()
    }
}
