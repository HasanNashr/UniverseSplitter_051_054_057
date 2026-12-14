use godot::prelude::*;

/// Port of `scripts/perf/async_stager.gd`: spread resource loading over frames.
///
/// The awaiting loops stay in GDScript (they need `SceneTree.process_frame`);
/// this helper owns the pure arithmetic: the budget clamp, progress, the
/// threaded decision and the stats dictionary.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAsyncStager {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvAsyncStager {
    /// `maxi(1, p_budget_usec)`.
    #[func]
    fn normalized_budget(budget_usec: i64) -> i64 {
        budget_usec.max(1)
    }

    /// Fraction of requested paths that already left the queue (1.0 if none).
    #[func]
    fn progress(paths: i64, queued: i64) -> f64 {
        if paths <= 0 {
            return 1.0;
        }
        (paths - queued) as f64 / paths as f64
    }

    #[func]
    fn threaded(allow_threads: bool, has_threads: bool) -> bool {
        allow_threads && has_threads
    }

    #[func]
    fn stats(
        requested: i64,
        max_slice_usec: i64,
        total_usec: i64,
        frames: i64,
        budget_usec: i64,
        threaded: bool,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("requested", &requested.to_variant());
        out.insert("max_slice_usec", &max_slice_usec.to_variant());
        out.insert("total_usec", &total_usec.to_variant());
        out.insert("frames", &frames.to_variant());
        out.insert("budget_usec", &budget_usec.to_variant());
        out.insert("threaded", &threaded.to_variant());
        out
    }
}
