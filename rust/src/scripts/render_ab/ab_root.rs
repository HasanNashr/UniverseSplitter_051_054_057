use godot::prelude::*;

use crate::core::rpg::result::variant_f64;

/// Port of `scripts/render_ab/ab_root.gd`: Phase 3 renderer A/B proof root.
///
/// The scene stays a Node (input, capture, JS bridge, renderer swapping);
/// this helper owns the pure bits: the p50/p95 percentile over the frame-time
/// buffer and the evidence screenshot key format.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAbRoot {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvAbRoot {
    /// `_percentile`: sort a copy, pick round(p * (n-1)) clamped to the array.
    #[func]
    fn percentile(values: Array<Variant>, p: f64) -> f64 {
        if values.is_empty() {
            return 0.0;
        }
        let mut sorted: Vec<f64> = values
            .iter_shared()
            .map(|value| variant_f64(&value))
            .collect();
        sorted.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
        let last = sorted.len() as i64 - 1;
        let index = ((p * last as f64).round() as i64).clamp(0, last);
        sorted[index as usize]
    }

    /// `"%02d-%s-%s" % [station_index, station.replace("-", "_"), id]`.
    #[func]
    fn shot_key(station_index: i64, station: GString, id: GString) -> GString {
        GString::from(
            format!(
                "{:02}-{}-{}",
                station_index,
                station.to_string().replace('-', "_"),
                id.to_string()
            )
            .as_str(),
        )
    }
}
