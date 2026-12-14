use godot::prelude::*;

/// Pure composition math for the Kampung benchmark scene builder.
///
/// build_kampung_benchmark.gd stays a SceneTree tool: it creates the nodes,
/// loads the pack scenes and saves the .tscn. This helper owns what decides
/// the composition: the organic terrain masks (ellipse blobs + lanes), the
/// atlas tile per ground cell (grass patches, path edges, pond shores) and the
/// grass hash. Seeded RNG picks stay in GDScript, so both paths consume the
/// same random sequence.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBuildKampungBenchmark {
    base: Base<RefCounted>,
}

/// Atlas coordinates (column, row) in the cleaned village atlas, mirrored
/// from the GDScript constants; they stay authored there.
const GRASS_FILL: [(i32, i32); 4] = [(0, 0), (1, 0), (1, 0), (0, 0)];
const GRASS_FLOWER: [(i32, i32); 3] = [(5, 0), (6, 0), (3, 0)];
const PATH_N: (i32, i32) = (0, 1);
const PATH_S: (i32, i32) = (3, 2);
const PATH_E: (i32, i32) = (6, 4);
const PATH_W: (i32, i32) = (6, 4);
const ALT_FLIP_H: i64 = 1;
const WATER_FILL: (i32, i32) = (0, 8);
const SHORE_N: (i32, i32) = (0, 6);
const SHORE_S: (i32, i32) = (4, 7);
const SHORE_E: (i32, i32) = (8, 7);
const SHORE_W: (i32, i32) = (9, 7);

fn v2(pair: (i32, i32)) -> Vector2i {
    Vector2i::new(pair.0, pair.1)
}

fn in_bounds(x: i64, y: i64, map_w: i64, map_h: i64) -> bool {
    x >= 0 && y >= 0 && x < map_w && y < map_h
}

fn mark(into: &mut Dictionary<Variant, Variant>, x: i64, y: i64) {
    into.insert(
        &Vector2i::new(x as i32, y as i32).to_variant(),
        &true.to_variant(),
    );
}

fn has_cell(cells: &Dictionary<Variant, Variant>, x: i64, y: i64) -> bool {
    cells.contains_key(&Vector2i::new(x as i32, y as i32).to_variant())
}

/// Organic ellipse with a wobbling radius, drawn exactly like the GDScript
/// helper (f32 Vector2 math, f64 trigonometry).
fn blob(
    center: Vector2,
    radii: Vector2,
    wobble: f64,
    phase: f64,
    map_w: i64,
    map_h: i64,
    into: &mut Dictionary<Variant, Variant>,
) {
    let cx = center.x as f64;
    let cy = center.y as f64;
    let rx = radii.x as f64;
    let ry = radii.y as f64;
    for y in (cy - ry - 2.0) as i64..(cy + ry + 3.0) as i64 {
        for x in (cx - rx - 2.0) as i64..(cx + rx + 3.0) as i64 {
            if !in_bounds(x, y, map_w, map_h) {
                continue;
            }
            let dx = (x as f64 + 0.5 - cx) / rx;
            let dy = (y as f64 + 0.5 - cy) / ry;
            let angle = dy.atan2(dx);
            let limit =
                1.0 + wobble * (angle * 3.0 + phase).sin() + 0.06 * (angle * 7.0 - phase).sin();
            let length = ((dx as f32).powi(2) + (dy as f32).powi(2)).sqrt() as f64;
            if length <= limit {
                mark(into, x, y);
            }
        }
    }
}

/// Rounded lane between two points, drawn exactly like the GDScript helper.
fn lane(
    from: Vector2,
    to: Vector2,
    width: f64,
    map_w: i64,
    map_h: i64,
    into: &mut Dictionary<Variant, Variant>,
) {
    let distance = from.distance_to(to) as f64;
    let steps = (distance * 3.0) as i64 + 1;
    for i in 0..=steps {
        let weight = (i as f64 / steps as f64) as f32;
        let point = from.lerp(to, weight);
        for y in (point.y as f64 - width) as i64..(point.y as f64 + width) as i64 + 1 {
            for x in (point.x as f64 - width) as i64..(point.x as f64 + width) as i64 + 1 {
                if !in_bounds(x, y, map_w, map_h) {
                    continue;
                }
                let dx = x as f32 + 0.5 - point.x;
                let dy = y as f32 + 0.5 - point.y;
                let distance = (dx * dx + dy * dy).sqrt() as f64;
                if distance <= width {
                    mark(into, x, y);
                }
            }
        }
    }
}

/// Grass atlas pick: soft 4x4-tile patches with rare flower accents.
fn grass_cell(x: i64, y: i64) -> Vector2i {
    let bx = x >> 2;
    let by = y >> 2;
    let h = ((bx.wrapping_mul(73856093)) ^ (by.wrapping_mul(19349663)) ^ 0x5bd1e995)
        .wrapping_abs()
        % 100;
    if h < 8 {
        let index = ((bx ^ by) % GRASS_FLOWER.len() as i64).wrapping_abs() as usize;
        return v2(GRASS_FLOWER[index]);
    }
    let index = ((bx.wrapping_mul(31).wrapping_add(by.wrapping_mul(17)))
        % GRASS_FILL.len() as i64)
        .wrapping_abs() as usize;
    v2(GRASS_FILL[index])
}

#[godot_api]
impl VvBuildKampungBenchmark {
    /// {"path": {Vector2i: true}, "water": {Vector2i: true}} for the benchmark
    /// layout: meandering road, plaza blob, lanes, door stubs and the pond.
    #[func]
    fn layout(map_w: i64, map_h: i64) -> Dictionary<Variant, Variant> {
        let mut path: Dictionary<Variant, Variant> = Dictionary::new();
        let mut water: Dictionary<Variant, Variant> = Dictionary::new();
        for x in 0..map_w {
            let center = 19.0 + (x as f64 * 0.22).sin() * 1.1;
            let half = 1.4 + (x as f64 * 0.13 + 1.0).sin() * 0.5;
            for y in (center - half).round() as i64..=(center + half).round() as i64 {
                mark(&mut path, x, y);
            }
        }
        blob(
            Vector2::new(25.5, 19.0),
            Vector2::new(7.5, 6.3),
            0.10,
            0.7,
            map_w,
            map_h,
            &mut path,
        );
        lane(
            Vector2::new(23.0, 24.0),
            Vector2::new(16.0, 29.5),
            1.6,
            map_w,
            map_h,
            &mut path,
        );
        lane(
            Vector2::new(9.5, 14.0),
            Vector2::new(9.5, 18.5),
            1.2,
            map_w,
            map_h,
            &mut path,
        );
        lane(
            Vector2::new(38.0, 13.5),
            Vector2::new(38.0, 18.5),
            1.2,
            map_w,
            map_h,
            &mut path,
        );
        blob(
            Vector2::new(9.0, 29.5),
            Vector2::new(5.4, 4.2),
            0.12,
            2.1,
            map_w,
            map_h,
            &mut water,
        );
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("path", &path.to_variant());
        out.insert("water", &water.to_variant());
        out
    }

    /// Grass atlas pick for one cell (hash of the 4x4 block).
    #[func]
    fn grass_at(x: i64, y: i64) -> Vector2i {
        grass_cell(x, y)
    }

    /// Row-major paint plan: [{"cell", "atlas", "alt", "dirt"}]. `dirt` marks a
    /// fully surrounded path cell; the caller picks its fill with the seeded
    /// RNG so the sequence matches the GDScript path.
    #[func]
    fn ground_plan(
        map_w: i64,
        map_h: i64,
        path_cells: Dictionary<Variant, Variant>,
        water_cells: Dictionary<Variant, Variant>,
    ) -> Array<Variant> {
        let mut plan = Array::<Variant>::new();
        for y in 0..map_h {
            for x in 0..map_w {
                let mut atlas = Vector2i::ZERO;
                let mut alt = 0i64;
                let mut dirt = false;
                if has_cell(&water_cells, x, y) {
                    if !has_cell(&water_cells, x, y - 1) {
                        atlas = v2(SHORE_N);
                    } else if !has_cell(&water_cells, x, y + 1) {
                        atlas = v2(SHORE_S);
                    } else if !has_cell(&water_cells, x - 1, y) {
                        atlas = v2(SHORE_W);
                    } else if !has_cell(&water_cells, x + 1, y) {
                        atlas = v2(SHORE_E);
                    } else {
                        atlas = v2(WATER_FILL);
                    }
                } else if has_cell(&path_cells, x, y) {
                    if !has_cell(&path_cells, x, y - 1) {
                        atlas = v2(PATH_N);
                    } else if !has_cell(&path_cells, x, y + 1) {
                        atlas = v2(PATH_S);
                    } else if !has_cell(&path_cells, x - 1, y) {
                        atlas = v2(PATH_W);
                        alt = ALT_FLIP_H;
                    } else if !has_cell(&path_cells, x + 1, y) {
                        atlas = v2(PATH_E);
                    } else {
                        dirt = true;
                    }
                } else {
                    atlas = grass_cell(x, y);
                }
                let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
                entry.insert(
                    "cell",
                    &Vector2i::new(x as i32, y as i32).to_variant(),
                );
                entry.insert("atlas", &atlas.to_variant());
                entry.insert("alt", &alt.to_variant());
                entry.insert("dirt", &dirt.to_variant());
                plan.push(&entry.to_variant());
            }
        }
        plan
    }
}
