use godot::prelude::*;

/// Rust mirror of CinematicTiming (editor-authored timing resource).
///
/// The `@export` fields stay on the GDScript Resource: the .tres points at the
/// script and the Inspector edits it. This class mirrors that state so the
/// shim's property getters can read it and every setter can push it back with
/// one `set_data` call.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCinematicTiming {
    base: Base<RefCounted>,
    insert_duration: f64,
    return_duration: f64,
    pan_fallback_ticks: f64,
    shot_marks: Array<Variant>,
    shot_titles: Array<Variant>,
    subtitle_marks: Array<Variant>,
}

#[godot_api]
impl VvCinematicTiming {
    /// Factory used by the shim's `_init`.
    #[func]
    fn create(
        insert_duration: f64,
        return_duration: f64,
        pan_fallback_ticks: f64,
        shot_marks: Array<Variant>,
        shot_titles: Array<Variant>,
        subtitle_marks: Array<Variant>,
    ) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            insert_duration,
            return_duration,
            pan_fallback_ticks,
            shot_marks,
            shot_titles,
            subtitle_marks,
        })
    }

    /// Push the complete GDScript state in one call (shim `_sync`).
    #[func]
    fn set_data(
        &mut self,
        insert_duration: f64,
        return_duration: f64,
        pan_fallback_ticks: f64,
        shot_marks: Array<Variant>,
        shot_titles: Array<Variant>,
        subtitle_marks: Array<Variant>,
    ) {
        self.insert_duration = insert_duration;
        self.return_duration = return_duration;
        self.pan_fallback_ticks = pan_fallback_ticks;
        self.shot_marks = shot_marks;
        self.shot_titles = shot_titles;
        self.subtitle_marks = subtitle_marks;
    }

    #[func]
    fn insert_duration(&self) -> f64 {
        self.insert_duration
    }

    #[func]
    fn return_duration(&self) -> f64 {
        self.return_duration
    }

    #[func]
    fn pan_fallback_ticks(&self) -> f64 {
        self.pan_fallback_ticks
    }

    #[func]
    fn shot_marks(&self) -> Array<Variant> {
        self.shot_marks.clone()
    }

    #[func]
    fn shot_titles(&self) -> Array<Variant> {
        self.shot_titles.clone()
    }

    #[func]
    fn subtitle_marks(&self) -> Array<Variant> {
        self.subtitle_marks.clone()
    }
}
