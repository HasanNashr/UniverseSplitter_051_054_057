use godot::prelude::*;

/// Pure helpers for `tests/perf/profile_world_load.gd`.
///
/// Resource loading and timing stay in GDScript (they need ResourceLoader and
/// Time); this class owns the engine-free parts: argument parsing and the
/// `[PROFILE]` report formatting.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvProfileWorldLoad {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvProfileWorldLoad {
    /// Parse `--mode=` / `--path=` from the user args (later duplicates win).
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut mode = GString::from("direct");
        let mut path = GString::new();
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--mode=") {
                mode = GString::from(rest);
            } else if let Some(rest) = text.strip_prefix("--path=") {
                path = GString::from(rest);
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("mode", &mode.to_variant());
        out.insert("path", &path.to_variant());
        out
    }

    /// `"[PROFILE] %-28s %8.1f ms  %s"`.
    #[func]
    fn format_timed(label: GString, dt_ms: f64, ok: bool) -> GString {
        let status = if ok { "ok" } else { "NULL" };
        GString::from(
            format!("[PROFILE] {:<28} {:>8.1} ms  {}", label.to_string(), dt_ms, status).as_str(),
        )
    }

    /// `"[PROFILE] %-28s %8.1f ms"`.
    #[func]
    fn format_call(label: GString, dt_ms: f64) -> GString {
        GString::from(format!("[PROFILE] {:<28} {:>8.1} ms", label.to_string(), dt_ms).as_str())
    }
}
