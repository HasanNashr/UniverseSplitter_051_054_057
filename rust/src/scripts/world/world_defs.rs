use godot::prelude::*;

/// Port of `scripts/world/world_defs.gd`: read-only access to the legacy v1
/// contract.
///
/// The script keeps the loaded documents and the region-layout binding; this
/// helper owns the pure geometry/entity rules: map pixel sizes, the minimap
/// encoding, anchor math for authored region markers (keep-number, shift
/// pair/tile/rect, apply anchor), graph neighbours, portal/gate lookup, tile
/// reads and the main-quest ladder.
///
/// Constants (TILE, SOLID_TILES, OOB_TILE, FLAG_BITS) stay in GDScript and are
/// passed in where the Rust rule needs them.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldDefs {
    base: Base<RefCounted>,
}

// --- Variant helpers ----------------------------------------------------

fn dict_of(value: Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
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

fn to_float(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return if flag { 1.0 } else { 0.0 };
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

fn to_text(value: &Variant) -> String {
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string();
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value.to_string();
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return format!("{}", float_value);
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return flag.to_string();
    }
    String::new()
}

fn array_field(dict: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    dict.get(key).map(plain_array).unwrap_or_default()
}

fn number_at(values: &Array<Variant>, index: usize) -> f64 {
    values.get(index).map(|value| to_float(&value)).unwrap_or(0.0)
}

/// Godot `is_equal_approx`: exact equality first, then a relative epsilon.
fn equal_approx(a: f64, b: f64) -> bool {
    if a == b {
        return true;
    }
    const CMP_EPSILON: f64 = 1e-5;
    let tolerance = CMP_EPSILON * a.abs();
    (a - b).abs() < tolerance
}

#[godot_api]
impl VvWorldDefs {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    #[func]
    fn map_pixel_size(size_tiles: Vector2i, tile: i64) -> Vector2i {
        Vector2i::new(size_tiles.x * tile as i32, size_tiles.y * tile as i32)
    }

    /// Legacy minimap encoding: {1: 1, 6: 2, other: 0} (collision section).
    #[func]
    fn minimap_value(tile_id: i64, encoding: Dictionary<Variant, Variant>) -> i64 {
        if let Some(value) = encoding.get(tile_id.to_string().as_str()) {
            return to_int(&value);
        }
        encoding
            .get("other")
            .map(|value| to_int(&value))
            .unwrap_or(0)
    }

    /// The anchor a record already sits at, mirroring region_layout.gd.
    #[func]
    fn record_anchor(kind: GString, rec: Dictionary<Variant, Variant>, tile: i64) -> Vector2 {
        match kind.to_string().as_str() {
            "npcs" => {
                let p = array_field(&rec, "position");
                Vector2::new(
                    number_at(&p, 0) as f32 + 8.0,
                    number_at(&p, 1) as f32 + 8.0,
                )
            }
            "signs" | "chests" | "plates" => {
                let t = array_field(&rec, "tile");
                Vector2::new(
                    (number_at(&t, 0) * tile as f64 + 8.0) as f32,
                    (number_at(&t, 1) * tile as f64 + 8.0) as f32,
                )
            }
            "portals" => {
                let r = array_field(&rec, "rect");
                Vector2::new(
                    (number_at(&r, 0) + number_at(&r, 2) * 0.5) as f32,
                    (number_at(&r, 1) + number_at(&r, 3) * 0.5) as f32,
                )
            }
            "gates" => {
                let g = array_field(&rec, "rect_px");
                Vector2::new(
                    (number_at(&g, 0) + number_at(&g, 2) * 0.5) as f32,
                    (number_at(&g, 1) + number_at(&g, 3)) as f32,
                )
            }
            "enemies" => {
                let c = array_field(&rec, "center");
                Vector2::new(number_at(&c, 0) as f32, number_at(&c, 1) as f32)
            }
            "trainers" => {
                let patrol = rec.get("patrol").map(dict_of).unwrap_or_default();
                let a = array_field(&patrol, "a");
                Vector2::new(
                    number_at(&a, 0) as f32 + 8.0,
                    number_at(&a, 1) as f32 + 8.0,
                )
            }
            _ => Vector2::ZERO,
        }
    }

    /// Keeps an int field an int when the shifted value is still integral.
    #[func]
    fn keep_number(original: Variant, value: f64) -> Variant {
        if original.get_type() == VariantType::INT && equal_approx(value, value.round()) {
            return (value.round() as i64).to_variant();
        }
        value.to_variant()
    }

    #[func]
    fn shift_pair(
        mut rec: Dictionary<Variant, Variant>,
        key: GString,
        delta: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let key = key.to_string();
        let pair = array_field(&rec, key.as_str());
        if pair.len() < 2 {
            return rec;
        }
        let mut shifted = Array::<Variant>::new();
        shifted.push(&Self::keep_number(
            pair.get(0).unwrap_or_default(),
            number_at(&pair, 0) + delta.x as f64,
        ));
        shifted.push(&Self::keep_number(
            pair.get(1).unwrap_or_default(),
            number_at(&pair, 1) + delta.y as f64,
        ));
        rec.insert(key.as_str(), &shifted.to_variant());
        rec
    }

    /// Tile coordinates follow the entity centre, so half-tile moves still land
    /// on a valid tile and an unmoved marker keeps the exact legacy tile.
    #[func]
    fn shift_tile(
        mut rec: Dictionary<Variant, Variant>,
        key: GString,
        delta: Vector2,
        tile: i64,
    ) -> Dictionary<Variant, Variant> {
        let key = key.to_string();
        let values = array_field(&rec, key.as_str());
        if values.is_empty() {
            return rec;
        }
        let center_x = number_at(&values, 0) * tile as f64 + 8.0 + delta.x as f64;
        let center_y = number_at(&values, 1) * tile as f64 + 8.0 + delta.y as f64;
        let mut shifted = Array::<Variant>::new();
        shifted.push(&((center_x / tile as f64).floor() as i64).to_variant());
        shifted.push(&((center_y / tile as f64).floor() as i64).to_variant());
        rec.insert(key.as_str(), &shifted.to_variant());
        rec
    }

    /// Only the origin moves; size (w, h) and any extra fields stay as authored.
    #[func]
    fn shift_rect(
        mut rec: Dictionary<Variant, Variant>,
        key: GString,
        delta: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let key = key.to_string();
        let mut out = array_field(&rec, key.as_str());
        if out.len() < 2 {
            return rec;
        }
        let first = Self::keep_number(
            out.get(0).unwrap_or_default(),
            number_at(&out, 0) + delta.x as f64,
        );
        let second = Self::keep_number(
            out.get(1).unwrap_or_default(),
            number_at(&out, 1) + delta.y as f64,
        );
        out.set(0, &first);
        out.set(1, &second);
        rec.insert(key.as_str(), &out.to_variant());
        rec
    }

    /// Moves every field a consumer reads by the marker delta instead of
    /// recomputing it, so legacy quirks survive an unmoved marker byte for
    /// byte and shift coherently when one is moved.
    #[func]
    fn apply_anchor(
        kind: GString,
        mut rec: Dictionary<Variant, Variant>,
        anchor: Vector2,
        tile: i64,
    ) -> Dictionary<Variant, Variant> {
        let kind_text = kind.to_string();
        let delta = anchor
            - Self::record_anchor(GString::from(kind_text.as_str()), rec.clone(), tile);
        if delta == Vector2::ZERO {
            return rec;
        }
        match kind_text.as_str() {
            "npcs" => {
                rec = Self::shift_pair(rec, "position".into(), delta);
                rec = Self::shift_pair(rec, "center".into(), delta);
                rec = Self::shift_tile(rec, "tile".into(), delta, tile);
            }
            "signs" | "chests" | "plates" => {
                rec = Self::shift_pair(rec, "center".into(), delta);
                rec = Self::shift_tile(rec, "tile".into(), delta, tile);
            }
            "portals" => {
                rec = Self::shift_rect(rec, "rect".into(), delta);
                rec = Self::shift_tile(rec, "center_tile".into(), delta, tile);
            }
            "gates" => {
                rec = Self::shift_rect(rec, "rect_px".into(), delta);
            }
            "enemies" => {
                rec = Self::shift_pair(rec, "center".into(), delta);
                rec = Self::shift_pair(rec, "position".into(), delta);
            }
            "trainers" => {
                let patrol = rec.get("patrol").map(dict_of).unwrap_or_default();
                let patrol = Self::shift_pair(patrol, "a".into(), delta);
                let patrol = Self::shift_pair(patrol, "b".into(), delta);
                rec.insert("patrol", &patrol.to_variant());
            }
            _ => {}
        }
        rec
    }

    /// Map-graph neighbours of one region (edges are [a, b] pairs).
    #[func]
    fn neighbors(index: i64, edges: Array<Variant>) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for edge in edges.iter_shared() {
            let edge = plain_array(edge);
            let a = edge.get(0).map(|value| to_int(&value)).unwrap_or(0);
            let b = edge.get(1).map(|value| to_int(&value)).unwrap_or(0);
            if a == index {
                out.push(&b.to_variant());
            } else if b == index {
                out.push(&a.to_variant());
            }
        }
        out
    }

    #[func]
    fn portal_between(portals: Array<Variant>, to_map: i64) -> Dictionary<Variant, Variant> {
        for portal in portals.iter_shared() {
            let portal = dict_of(portal);
            if portal
                .get("target_map")
                .map(|value| to_int(&value))
                .unwrap_or(-1)
                == to_map
            {
                return portal;
            }
        }
        Dictionary::new()
    }

    #[func]
    fn gate_by_id(gates: Array<Variant>, gate_id: i64) -> Dictionary<Variant, Variant> {
        for gate in gates.iter_shared() {
            let gate = dict_of(gate);
            if gate.get("id").map(|value| to_int(&value)).unwrap_or(-1) == gate_id {
                return gate;
            }
        }
        Dictionary::new()
    }

    #[func]
    fn tile_at(tiles: Array<Variant>, w: i64, h: i64, tx: i64, ty: i64, oob: i64) -> i64 {
        if tx < 0 || ty < 0 || tx >= w || ty >= h {
            return oob;
        }
        tiles
            .get((ty * w + tx) as usize)
            .map(|value| to_int(&value))
            .unwrap_or(0)
    }

    #[func]
    fn is_solid_tile(tile_id: i64, solid: Array<Variant>) -> bool {
        solid.contains(&tile_id.to_variant())
    }

    #[func]
    fn spawn(map: Dictionary<Variant, Variant>) -> Vector2 {
        let s = array_field(&map, "spawn");
        Vector2::new(number_at(&s, 0) as f32, number_at(&s, 1) as f32)
    }

    /// Main quest ladder: first matching stage in priority order
    /// (ending > key > quest > default), exactly like GameEngine::get_quest_text.
    /// `flag_bits` is the merged name -> bit lookup built by the shim.
    #[func]
    fn main_quest_text(
        stages: Array<Variant>,
        flags: i64,
        flag_bits: Dictionary<Variant, Variant>,
    ) -> GString {
        for stage in stages.iter_shared() {
            let stage = dict_of(stage);
            let flag_name = stage.get("flag").unwrap_or_default();
            if flag_name.get_type() == VariantType::NIL {
                return GString::from(to_text(&stage.get("text").unwrap_or_default()).as_str());
            }
            let bit = flag_bits
                .get(to_text(&flag_name).as_str())
                .map(|value| to_int(&value))
                .unwrap_or(0);
            if bit != 0 && (flags & bit) != 0 {
                return GString::from(to_text(&stage.get("text").unwrap_or_default()).as_str());
            }
        }
        GString::new()
    }

    /// Dialogue pages as text (`str(p)` for every entry).
    #[func]
    fn dialogue_pages_text(pages: Array<Variant>) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for page in pages.iter_shared() {
            out.push(&GString::from(to_text(&page).as_str()).to_variant());
        }
        out
    }

    /// First progress-key definition with the requested key.
    #[func]
    fn progress_key_def(entries: Array<Variant>, key: GString) -> Dictionary<Variant, Variant> {
        let key = key.to_string();
        for entry in entries.iter_shared() {
            let entry = dict_of(entry);
            if entry
                .get("key")
                .map(|value| to_text(&value))
                .unwrap_or_default()
                == key
            {
                return entry;
            }
        }
        Dictionary::new()
    }
}
