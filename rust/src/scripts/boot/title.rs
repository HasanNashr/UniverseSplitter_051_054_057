use godot::prelude::*;

/// Pure readout/sizing logic for the title screen (scripts/boot/title.gd).
///
/// The Control tree and the autoload calls stay in GDScript; this helper
/// builds the text/number payloads the shim applies to the nodes.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvTitle;

#[godot_api]
impl VvTitle {
    /// "viewport: <w>x<h> logis | <w>x<h> jendela | <orientasi>"
    #[func]
    fn viewport_text(logical: Vector2, window: Vector2i) -> GString {
        let orientation = if window.x >= window.y {
            "landscape"
        } else {
            "portrait"
        };
        GString::from(
            format!(
                "viewport: {}x{} logis | {}x{} jendela | {}",
                logical.x as i64, logical.y as i64, window.x, window.y, orientation
            )
            .as_str(),
        )
    }

    /// Width for the two main buttons: 240..360, leaving 48 px of margin.
    #[func]
    fn button_width(logical_x: f64) -> f64 {
        (logical_x - 48.0).clamp(240.0, 360.0)
    }

    /// Save line under the buttons.
    #[func]
    fn save_summary(has_save: bool, persistent: bool) -> GString {
        let storage = if persistent {
            "persisten"
        } else {
            "tidak persisten"
        };
        let state = if has_save { "ada" } else { "belum ada" };
        GString::from(format!("simpanan lokal: {} · penyimpanan {}", state, storage).as_str())
    }

    /// QA bridge title state.
    #[func]
    fn qa_state(
        has_save: bool,
        persistent: bool,
        audio_unlocked: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert("has_save", &has_save.to_variant());
        out.insert("persistent", &persistent.to_variant());
        out.insert("audio_unlocked", &audio_unlocked.to_variant());
        out
    }
}
