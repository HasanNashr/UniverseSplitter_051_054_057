use godot::prelude::*;

/// Turn order for the battle round, ported from `GameEngine::build_order`.
///
/// Actors are ally indexes (0..n-1) or `ENEMY` (-1). Rust sorts by speed
/// descending with a stable sort, so equal speeds keep insertion order: all
/// allies in party order first, then the enemy. The comparator also falls back
/// to the original slot so the result never depends on sort stability.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvTurnScheduler {
    base: Base<RefCounted>,
}

const ENEMY: i64 = -1;

/// GDScript `float(value)`: floats first, then ints.
fn to_f64(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    0.0
}

#[godot_api]
impl VvTurnScheduler {
    /// `allies` is an Array of AllyState-like objects with `speed` and `downed`.
    #[func]
    fn build_order(allies: Array<Variant>, enemy_speed: f64) -> Array<Variant> {
        let mut entries: Vec<(i64, f64, i64)> = Vec::new();
        for (index, ally) in allies.iter_shared().enumerate() {
            let Ok(object) = ally.try_to::<Gd<Object>>() else {
                continue;
            };
            let downed = object
                .get("downed")
                .try_to::<bool>()
                .unwrap_or(false);
            if downed {
                continue;
            }
            let speed = to_f64(&object.get("speed"));
            let slot = entries.len() as i64;
            entries.push((index as i64, speed, slot));
        }
        let slot = entries.len() as i64;
        entries.push((ENEMY, enemy_speed, slot));
        entries.sort_by(|a, b| {
            if a.1 == b.1 {
                a.2.cmp(&b.2)
            } else {
                b.1.partial_cmp(&a.1).unwrap_or(std::cmp::Ordering::Equal)
            }
        });
        entries
            .into_iter()
            .map(|entry| entry.0.to_variant())
            .collect()
    }

    #[func]
    fn actor_speed(actor: i64, allies: Array<Variant>, enemy_speed: f64) -> f64 {
        if actor == ENEMY {
            return enemy_speed;
        }
        if actor < 0 {
            return 0.0;
        }
        allies
            .get(actor as usize)
            .and_then(|value| value.try_to::<Gd<Object>>().ok())
            .map(|object| to_f64(&object.get("speed")))
            .unwrap_or(0.0)
    }
}

