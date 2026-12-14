use godot::prelude::*;

/// Pure helpers behind `tests/world/run_playthrough.gd`.
///
/// The runner keeps the live world, the clock, the input and every log line;
/// this class only carries the deterministic utilities: command-line parsing,
/// tile/centre geometry, entity centre resolution, the trace flag text and the
/// world-graph BFS used to pick the next map toward a target.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunPlaythrough {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn to_float(value: &Variant) -> f64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    0.0
}

fn plain_array(value: &Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn plain_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn array_float(values: &Array<Variant>, index: i64) -> f64 {
    values
        .get(index as usize)
        .map(|value| to_float(&value))
        .unwrap_or(0.0)
}

fn array_int(values: &Array<Variant>, index: i64) -> i64 {
    values
        .get(index as usize)
        .map(|value| to_int(&value))
        .unwrap_or(0)
}

fn entity_center_value(rec: &Dictionary<Variant, Variant>) -> Vector2 {
    if let Some(value) = rec.get("center") {
        let center = plain_array(&value);
        return Vector2::new(array_float(&center, 0) as f32, array_float(&center, 1) as f32);
    }
    if let Some(value) = rec.get("tile") {
        let tile = plain_array(&value);
        return Vector2::new(
            (array_float(&tile, 0) * 16.0 + 8.0) as f32,
            (array_float(&tile, 1) * 16.0 + 8.0) as f32,
        );
    }
    if let Some(value) = rec.get("position") {
        let position = plain_array(&value);
        return Vector2::new(
            (array_float(&position, 0) + 8.0) as f32,
            (array_float(&position, 1) + 8.0) as f32,
        );
    }
    if let Some(value) = rec.get("center_tile") {
        let center_tile = plain_array(&value);
        return Vector2::new(
            (array_float(&center_tile, 0) * 16.0 + 8.0) as f32,
            (array_float(&center_tile, 1) * 16.0 + 8.0) as f32,
        );
    }
    if let Some(value) = rec.get("patrol") {
        // Trainers carry only their patrol segment; the actor is drawn at "a".
        let patrol = plain_dict(&value);
        let a = plain_array(&patrol.get("a").unwrap_or_default());
        return Vector2::new(
            (array_float(&a, 0) + 8.0) as f32,
            (array_float(&a, 1) + 8.0) as f32,
        );
    }
    Vector2::ZERO
}

/// defs.neighbors(index) over the world graph edges, in edge order.
fn neighbors_of(index: i64, edges: &Array<Variant>) -> Vec<i64> {
    let mut out = Vec::new();
    for edge_value in edges.iter_shared() {
        let edge = plain_array(&edge_value);
        let a = array_int(&edge, 0);
        let b = array_int(&edge, 1);
        if a == index {
            out.push(b);
        } else if b == index {
            out.push(a);
        }
    }
    out
}

#[godot_api]
impl VvRunPlaythrough {
    /// `{"plan", "trace", "skip_cutscene", "verbose", "max_ticks"}` from the
    /// user command line (after `--`).
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut plan = GString::from("main");
        let mut trace = GString::new();
        let mut skip_cutscene = false;
        let mut verbose = false;
        let mut max_ticks = 900_000_i64;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if let Some(rest) = text.strip_prefix("--plan=") {
                plan = GString::from(rest);
            } else if let Some(rest) = text.strip_prefix("--trace=") {
                trace = GString::from(rest);
            } else if text == "--skip-cutscene" {
                skip_cutscene = true;
            } else if text == "--verbose" {
                verbose = true;
            } else if let Some(rest) = text.strip_prefix("--max-ticks=") {
                max_ticks = rest.trim().parse::<i64>().unwrap_or(0);
            }
        }
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("plan", &plan.to_variant());
        out.insert("trace", &trace.to_variant());
        out.insert("skip_cutscene", &skip_cutscene.to_variant());
        out.insert("verbose", &verbose.to_variant());
        out.insert("max_ticks", &max_ticks.to_variant());
        out
    }

    /// Pixel position -> tile (floor division by 16).
    #[func]
    fn tile_of(pos: Vector2) -> Vector2i {
        Vector2i::new(
            (pos.x / 16.0).floor() as i32,
            (pos.y / 16.0).floor() as i32,
        )
    }

    /// Tile -> centre pixel.
    #[func]
    fn center_of_tile(tile: Vector2i) -> Vector2 {
        Vector2::new(tile.x as f32 * 16.0 + 8.0, tile.y as f32 * 16.0 + 8.0)
    }

    /// Centre pixel of an entity record (center, tile, position, center_tile
    /// or patrol.a, in that order).
    #[func]
    fn entity_center(rec: Dictionary<Variant, Variant>) -> Vector2 {
        entity_center_value(&rec)
    }

    /// Trace line for the current progress flags.
    #[func]
    fn flags_text(
        flags: i64,
        sq: i64,
        vg: bool,
        fc: i64,
        chart: bool,
        report: bool,
        keys: i64,
        coins: i64,
    ) -> GString {
        GString::from(
            format!(
                "f={} sq={} vg={} fc={} chart={} report={} keys={} coins={}",
                flags,
                sq,
                i64::from(vg),
                fc,
                i64::from(chart),
                i64::from(report),
                keys,
                coins
            )
            .as_str(),
        )
    }

    /// First hop on a shortest world-graph path from `from_map` to `target`,
    /// or -1 when there is none. Mirrors the runner's BFS over
    /// WorldDefs.neighbors.
    #[func]
    fn next_map_towards(edges: Array<Variant>, from_map: i64, target: i64) -> i64 {
        if from_map == target {
            return -1;
        }
        let mut queue: Vec<i64> = vec![from_map];
        let mut head = 0_usize;
        let mut came = Dictionary::<Variant, Variant>::new();
        came.insert(&from_map.to_variant(), &from_map.to_variant());
        while head < queue.len() {
            let current = queue[head];
            head += 1;
            for next in neighbors_of(current, &edges) {
                if came.contains_key(&next.to_variant()) {
                    continue;
                }
                came.insert(&next.to_variant(), &current.to_variant());
                if next == target {
                    let mut node = target;
                    loop {
                        let parent = match came.get(&node.to_variant()) {
                            Some(value) => to_int(&value),
                            None => return -1,
                        };
                        if parent == from_map {
                            return node;
                        }
                        node = parent;
                    }
                }
                queue.push(next);
            }
        }
        -1
    }
}
