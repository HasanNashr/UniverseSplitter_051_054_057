use godot::classes::Image;
use godot::prelude::*;

/// Pure tile picking and palette adaptation for
/// `tools/bake_m8_terrain_transitions.gd`.
///
/// The SceneTree script keeps the region scenes, TileSet resources, JSON
/// metadata and image IO; this helper owns the custom cardinal-mask match,
/// the bank selection, the diagonal corner rules and the colour sampling used
/// to adapt each bank's fringe to the real neighbour terrain.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBakeM8TerrainTransitions {
    base: Base<RefCounted>,
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

/// Reads an Array of any element type as a plain Variant array.
fn plain_array(value: Variant) -> Array<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array;
    }
    let mut out = Array::<Variant>::new();
    if let Ok(any) = value.try_to::<AnyArray>() {
        for entry in any.iter_shared() {
            out.push(&entry);
        }
    }
    out
}

fn dict_of(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn matches(tiles: &Array<Variant>, w: i64, h: i64, x: i64, y: i64, id: i64) -> bool {
    if x < 0 || y < 0 || x >= w || y >= h {
        return false;
    }
    tiles
        .get((y * w + x) as usize)
        .map(|tile| to_int(&tile) == id)
        .unwrap_or(false)
}

fn popcount(mask: i64) -> i64 {
    let mut count = 0i64;
    for bit in 0..4 {
        if mask & (1 << bit) != 0 {
            count += 1;
        }
    }
    count
}

/// `table[bank][key]` as an atlas coordinate, (-1, -1) when absent.
fn nested_coord(table: &Dictionary<Variant, Variant>, bank: i64, key: Variant) -> Vector2i {
    table
        .get(bank)
        .map(|per_bank| dict_of(&per_bank))
        .and_then(|per_bank| per_bank.get(&key))
        .and_then(|coord| coord.try_to::<Vector2i>().ok())
        .unwrap_or(Vector2i::new(-1, -1))
}

#[godot_api]
impl VvBakeM8TerrainTransitions {
    /// `--force` and `--region=N` user arguments.
    #[func]
    fn parse_args(args: PackedStringArray) -> Dictionary<Variant, Variant> {
        let mut force = false;
        let mut only = -1i64;
        for arg in args.as_slice() {
            let text = arg.to_string();
            if text == "--force" {
                force = true;
            } else if let Some(rest) = text.strip_prefix("--region=") {
                let trimmed = rest.trim();
                only = trimmed
                    .parse::<i64>()
                    .or_else(|_| trimmed.parse::<f64>().map(|value| value as i64))
                    .unwrap_or(0);
            }
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("force", &force.to_variant());
        out.insert("only", &only.to_variant());
        out
    }

    /// Highest-coverage bank wins; ties keep the lower bank index. A cardinal
    /// overlay always beats an isolated diagonal patch because only one tile
    /// can live on a cell.
    #[func]
    fn pick_tile(
        tiles: Array<Variant>,
        w: i64,
        h: i64,
        x: i64,
        y: i64,
        host: i64,
        banks: Dictionary<Variant, Variant>,
        masks: Dictionary<Variant, Variant>,
        corners: Dictionary<Variant, Variant>,
    ) -> Vector2i {
        let mut best = Vector2i::new(-1, -1);
        let mut best_score = 0i64;
        let mut best_bank = 999i64;
        for (bank_key, pair_value) in banks.iter_shared() {
            let bank = to_int(&bank_key);
            let pair = plain_array(pair_value);
            if host != pair.get(0).map(|value| to_int(&value)).unwrap_or(0) {
                continue;
            }
            let neighbor = pair.get(1).map(|value| to_int(&value)).unwrap_or(0);
            let mut mask = 0i64;
            if matches(&tiles, w, h, x, y - 1, neighbor) {
                mask |= 1;
            }
            if matches(&tiles, w, h, x + 1, y, neighbor) {
                mask |= 2;
            }
            if matches(&tiles, w, h, x, y + 1, neighbor) {
                mask |= 4;
            }
            if matches(&tiles, w, h, x - 1, y, neighbor) {
                mask |= 8;
            }
            if mask == 0 {
                continue;
            }
            let score = popcount(mask);
            if score > best_score || (score == best_score && bank < best_bank) {
                best = nested_coord(&masks, bank, mask.to_variant());
                best_score = score;
                best_bank = bank;
            }
        }
        if best != Vector2i::new(-1, -1) {
            return best;
        }
        // Isolated diagonal patches: the diagonal is the neighbor and neither
        // adjacent cardinal side is.
        for (bank_key, pair_value) in banks.iter_shared() {
            let bank = to_int(&bank_key);
            let pair = plain_array(pair_value);
            if host != pair.get(0).map(|value| to_int(&value)).unwrap_or(0) {
                continue;
            }
            let neighbor = pair.get(1).map(|value| to_int(&value)).unwrap_or(0);
            for corner in ["NW", "NE", "SE", "SW"] {
                let dx = if corner.contains('W') { -1 } else { 1 };
                let dy = if corner.contains('N') { -1 } else { 1 };
                if !matches(&tiles, w, h, x + dx, y + dy, neighbor) {
                    continue;
                }
                if matches(&tiles, w, h, x + dx, y, neighbor)
                    || matches(&tiles, w, h, x, y + dy, neighbor)
                {
                    continue;
                }
                return nested_coord(&corners, bank, GString::from(corner).to_variant());
            }
        }
        Vector2i::new(-1, -1)
    }

    #[func]
    fn popcount(mask: i64) -> i64 {
        popcount(mask)
    }

    /// Bank index of a chosen atlas coordinate (rows are two per bank).
    #[func]
    fn bank_of(atlas: Vector2i) -> i64 {
        (atlas.y / 2) as i64
    }

    /// Mean RGB of one 32x32 terrain tile, opaque or not (the legacy atlas has
    /// no alpha holes).
    #[func]
    fn tile_mean(image: Gd<Image>, id: i64, row: i64) -> Color {
        let width = image.get_width() as i64;
        let height = image.get_height() as i64;
        let mut sum = Vector3::ZERO;
        let mut count = 0i64;
        for y in row * 32..row * 32 + 32 {
            for x in id * 32..id * 32 + 32 {
                if x >= width || y >= height {
                    continue;
                }
                let color = image.get_pixel(x as i32, y as i32);
                sum = sum + Vector3::new(color.r, color.g, color.b);
                count += 1;
            }
        }
        mean_color(sum, count)
    }

    /// Mean of one bank's mask-15 overlay (the full fringe), opaque pixels
    /// only.
    #[func]
    fn overlay_mean(image: Gd<Image>, bank: i64) -> Color {
        let mut sum = Vector3::ZERO;
        let mut count = 0i64;
        for y in bank * 32..bank * 32 + 16 {
            for x in 15 * 16..16 * 16 {
                let color = image.get_pixel(x as i32, y as i32);
                if color.a <= 0.0 {
                    continue;
                }
                sum = sum + Vector3::new(color.r, color.g, color.b);
                count += 1;
            }
        }
        mean_color(sum, count)
    }

    /// Per-channel scale so a bank's fringe mean matches the target terrain
    /// colour, clamped to the range the delivery was tuned for.
    #[func]
    fn adapt_factor(target: Color, source: Color) -> Vector3 {
        let channel = |target: f32, source: f32| (target / source.max(0.001)).clamp(0.55, 1.8);
        Vector3::new(
            channel(target.r, source.r),
            channel(target.g, source.g),
            channel(target.b, source.b),
        )
    }

    /// Scale one bank's opaque pixels in place, alpha untouched.
    #[func]
    fn adapt_pixels(mut image: Gd<Image>, bank: i64, factor: Vector3) {
        for py in bank * 32..bank * 32 + 32 {
            for px in 0..256 {
                let color = image.get_pixel(px, py as i32);
                if color.a <= 0.0 {
                    continue;
                }
                image.set_pixel(
                    px,
                    py as i32,
                    Color::from_rgba(
                        (color.r * factor.x).clamp(0.0, 1.0),
                        (color.g * factor.y).clamp(0.0, 1.0),
                        (color.b * factor.z).clamp(0.0, 1.0),
                        color.a,
                    ),
                );
            }
        }
    }
}

fn mean_color(sum: Vector3, count: i64) -> Color {
    let denominator = count.max(1) as f32;
    Color::from_rgba(
        sum.x / denominator,
        sum.y / denominator,
        sum.z / denominator,
        1.0,
    )
}
