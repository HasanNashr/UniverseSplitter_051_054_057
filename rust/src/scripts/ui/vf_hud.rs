use godot::prelude::*;

/// Port of `scripts/ui/vf_hud.gd`: the field HUD.
///
/// The script stays a CanvasLayer node (scene binding, signals, JavaScript
/// bridge). This helper owns the pure decisions: the responsive layout state,
/// the viewport caption and the small text/id formats the HUD writes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfHud {
    base: Base<RefCounted>,
}

const SHORT_HEIGHT: f64 = 560.0;
const NARROW_WIDTH: f64 = 720.0;

#[godot_api]
impl VvVfHud {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Decisions of `_apply_layout` for the current viewport.
    #[func]
    fn layout_state(logical: Vector2) -> Dictionary<Variant, Variant> {
        let short = (logical.y as f64) < SHORT_HEIGHT;
        let narrow = (logical.x as f64) < NARROW_WIDTH;
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("short", &short.to_variant());
        out.insert("narrow", &narrow.to_variant());
        out.insert("pad", &(if short { 8 } else { 14 }).to_variant());
        out.insert("brand_visible", &(!narrow).to_variant());
        out.insert("objective_visible", &(!short).to_variant());
        out.insert("pos_visible", &(!short).to_variant());
        out.insert(
            "viewport_visible",
            &(!short && !narrow).to_variant(),
        );
        out.insert("hint_visible", &(!narrow).to_variant());
        out.insert(
            "prompt_font_size",
            &(if short { 14 } else { 18 }).to_variant(),
        );
        out.insert(
            "toast_font_size",
            &(if short { 11 } else { 14 }).to_variant(),
        );
        out.insert(
            "zone_font_size",
            &(if short { 13 } else { 16 }).to_variant(),
        );
        out
    }

    /// `"%dx%d logis · %s"` with the orientation of the real window.
    #[func]
    fn viewport_text(logical: Vector2, window: Vector2i) -> GString {
        let orientation = if window.x >= window.y {
            "landscape"
        } else {
            "portrait"
        };
        GString::from(
            format!(
                "{}x{} logis · {}",
                logical.x as i64, logical.y as i64, orientation
            )
            .as_str(),
        )
    }

    #[func]
    fn supplies_text(coins: i64, tonics: i64) -> GString {
        GString::from(format!("{} koin · {} tonik", coins, tonics).as_str())
    }

    #[func]
    fn objective_text(main_quest: GString) -> GString {
        GString::from(format!("Tujuan: {}", main_quest.to_string()).as_str())
    }

    /// QA bridge command -> semantic action ("menu", "save", "load" or "").
    #[func]
    fn qa_action(command: GString) -> GString {
        match command.to_string().as_str() {
            "openMenu" => "menu".into(),
            "save" => "save".into(),
            "load" => "load".into(),
            _ => GString::new(),
        }
    }
}
