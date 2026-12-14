use godot::prelude::*;

/// Port of `scripts/world/world_view.gd`: layered 2D world view.
///
/// The script stays the Node2D that owns layers, nodes, streaming and the
/// per-frame presentation. This helper owns its pure geometry/selection rules:
/// entity centres and tiles, sprite fit metrics, the player animation name and
/// speed, camera target, canopy/scenery proximity fades and flower scaling.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldView {
    base: Base<RefCounted>,
}

const TILE: f64 = 16.0;
const DIR_NAMES: [&str; 4] = ["down", "left", "right", "up"];

fn dict_of(value: Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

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

fn to_float(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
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
    String::new()
}

fn number_at(values: &Array<Variant>, index: usize) -> f64 {
    values.get(index).map(|value| to_float(&value)).unwrap_or(0.0)
}

#[godot_api]
impl VvWorldView {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// Interaction centre of an entity record (center > tile > position).
    #[func]
    fn center_of(rec: Dictionary<Variant, Variant>) -> Vector2 {
        if let Some(value) = rec.get("center") {
            let c = plain_array(value);
            return Vector2::new(number_at(&c, 0) as f32, number_at(&c, 1) as f32);
        }
        if let Some(value) = rec.get("tile") {
            let t = plain_array(value);
            return Vector2::new(
                (number_at(&t, 0) * TILE + 8.0) as f32,
                (number_at(&t, 1) * TILE + 8.0) as f32,
            );
        }
        if let Some(value) = rec.get("position") {
            let p = plain_array(value);
            return Vector2::new(
                number_at(&p, 0) as f32 + 8.0,
                number_at(&p, 1) as f32 + 8.0,
            );
        }
        Vector2::ZERO
    }

    /// Tile reserved by an entity record (tile > center > position > rect >
    /// rect_px > patrol), or (-1, -1) when the record has no placement.
    #[func]
    fn record_tile(rec: Dictionary<Variant, Variant>) -> Vector2i {
        if let Some(value) = rec.get("tile") {
            let t = plain_array(value);
            return Vector2i::new(number_at(&t, 0) as i32, number_at(&t, 1) as i32);
        }
        let mut point = Vector2::new(-1.0, -1.0);
        if let Some(value) = rec.get("center") {
            let c = plain_array(value);
            point = Vector2::new(number_at(&c, 0) as f32, number_at(&c, 1) as f32);
        } else if let Some(value) = rec.get("position") {
            let p = plain_array(value);
            point = Vector2::new(number_at(&p, 0) as f32 + 8.0, number_at(&p, 1) as f32 + 8.0);
        } else if let Some(value) = rec.get("rect") {
            let r = plain_array(value);
            point = Vector2::new(
                (number_at(&r, 0) + number_at(&r, 2) * 0.5) as f32,
                (number_at(&r, 1) + number_at(&r, 3) * 0.5) as f32,
            );
        } else if let Some(value) = rec.get("rect_px") {
            let r = plain_array(value);
            point = Vector2::new(
                (number_at(&r, 0) + number_at(&r, 2) * 0.5) as f32,
                (number_at(&r, 1) + number_at(&r, 3) * 0.5) as f32,
            );
        } else if let Some(value) = rec.get("patrol") {
            let patrol = dict_of(value);
            let a = patrol.get("a").map(plain_array).unwrap_or_default();
            point = Vector2::new(number_at(&a, 0) as f32 + 8.0, number_at(&a, 1) as f32 + 8.0);
        }
        if point.x < 0.0 {
            return Vector2i::new(-1, -1);
        }
        Vector2i::new(
            (point.x as f64 / TILE).floor() as i32,
            (point.y as f64 / TILE).floor() as i32,
        )
    }

    /// `_fit_actor` scale/offset for a texture of `texture_height` pixels.
    #[func]
    fn fit_metrics(texture_height: f64, height: f64) -> Dictionary<Variant, Variant> {
        let scale = height / texture_height.max(1.0);
        let mut out = Dictionary::new();
        out.insert("scale", &scale.to_variant());
        out.insert(
            "offset",
            &Vector2::new(0.0, -(texture_height as f32) * 0.5).to_variant(),
        );
        out
    }

    /// `_apply_pack_player_animation` animation choice. `available` is the
    /// list of animation names in the SpriteFrames resource; "" means the
    /// caller should keep the current animation.
    #[func]
    fn pack_animation(
        direction: i64,
        moving: bool,
        sprinting: bool,
        available: Array<Variant>,
    ) -> GString {
        let index = direction.clamp(0, 3) as usize;
        let dir_name = DIR_NAMES[index];
        let has = |name: &str| available.iter_shared().any(|entry| to_text(&entry) == name);
        let mut animation = format!("idle_{}", dir_name);
        if moving {
            let run = format!("run_{}", dir_name);
            animation = if sprinting && has(run.as_str()) {
                run
            } else {
                format!("walk_{}", dir_name)
            };
        }
        if !has(animation.as_str()) {
            animation = format!("{}_{}", if moving { "walk" } else { "idle" }, dir_name);
        }
        if !has(animation.as_str()) {
            return GString::new();
        }
        GString::from(animation.as_str())
    }

    /// Authored run cycles keep 1.0; only the legacy walk cycle gets the old
    /// 1.35x sprint speed-up.
    #[func]
    fn pack_speed_scale(moving: bool, sprinting: bool, animation: GString) -> f64 {
        if moving && sprinting && !animation.to_string().starts_with("run_") {
            1.35
        } else {
            1.0
        }
    }

    /// Canopy sprites fade when the player is close to them.
    #[func]
    fn canopy_near(canopy: Vector2, center: Vector2) -> bool {
        (canopy.x - center.x).abs() < 44.0 && (canopy.y - (center.y - 6.0)).abs() < 36.0
    }

    /// Authored trees are y-sorted with the player: fade only while the player
    /// is behind them.
    #[func]
    fn authored_canopy_behind(prop: Vector2, center: Vector2) -> bool {
        let feet_y = center.y + 8.0;
        let dy = prop.y - feet_y;
        dy > 0.0 && dy < 90.0 && (prop.x - center.x).abs() < 46.0
    }

    /// Streamed scenery fades only when overlapping the player's foreground.
    #[func]
    fn scenery_near(scenery: Vector2, center: Vector2) -> bool {
        let distance = scenery - (center + Vector2::new(0.0, 8.0));
        distance.x.abs() < 15.0 && distance.y > 0.0 && distance.y < 30.0
    }

    /// Camera top-left target, clamped to the map (legacy camera).
    #[func]
    fn camera_target(center: Vector2, logical_size: Vector2, map_size: Vector2) -> Vector2 {
        let upper = Vector2::new(
            (map_size.x - logical_size.x).max(0.0),
            (map_size.y - logical_size.y).max(0.0),
        );
        let target = center - logical_size * 0.5;
        Vector2::new(
            target.x.clamp(0.0, upper.x),
            target.y.clamp(0.0, upper.y),
        )
    }

    /// Flower decal scale for a tile (0.10, 0.13 or 0.16).
    #[func]
    fn decor_scale(x: i64, y: i64) -> f64 {
        let r = (x + y) % 3;
        let r = if r < 0 { r + 3 } else { r };
        0.10 + 0.03 * r as f64
    }

    /// `_apply_enemy_flipbook` fit for a Vol.3 frame: scale plus the
    /// anchor-margin offset.
    #[func]
    fn enemy_anim_metrics(texture_height: f64, anchor_margin: f64) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(
            "scale",
            &(23.0 / texture_height.max(1.0)).to_variant(),
        );
        out.insert(
            "offset",
            &Vector2::new(
                0.0,
                -((texture_height * 0.5 - anchor_margin) as f32),
            )
            .to_variant(),
        );
        out
    }
}
