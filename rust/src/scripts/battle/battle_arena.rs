use godot::prelude::*;
use std::cmp::Ordering;

/// Layout and presentation math for the native visual battlefield.
///
/// The Control stays a GDScript node: it owns the exported tuning, the art
/// slots, the overlay/background/ground-fx children and the draw calls. One
/// helper instance follows that node for the whole scene: `sync_config`
/// mirrors the @export values once, `set_profile`/`set_battle` hold the
/// resolved resources, and every query takes the current view size so a
/// resized arena never reads stale geometry.
///
/// Nothing here mutates combat state; it only answers where and how big the
/// presentation should be, mirroring the legacy arena formulas exactly.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleArena {
    base: Base<RefCounted>,
    config: Dictionary<Variant, Variant>,
    profile: Option<Gd<Object>>,
    battle: Option<Gd<Object>>,
}

const BOSS_PRESENTATION_KINDS: [i64; 3] = [4, 5, 6];
const ACTIVE_RING_COLOR: Color = Color::from_rgba(0.94, 0.91, 0.85, 1.0);

fn v2(x: impl Into<f64>, y: impl Into<f64>) -> Vector2 {
    Vector2::new(x.into() as f32, y.into() as f32)
}

fn full_rect() -> Rect2 {
    Rect2::new(Vector2::ZERO, Vector2::ONE)
}

/// GDScript `int(value)`: ints first, then floats and bools.
fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(flag) = value.try_to::<bool>() {
        return i64::from(flag);
    }
    0
}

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

fn is_equal_approx(a: f64, b: f64) -> bool {
    if a == b {
        return true;
    }
    let mut tolerance = 1e-5 * a.abs();
    if tolerance < 1e-5 {
        tolerance = 1e-5;
    }
    (a - b).abs() < tolerance
}

/// Normalises any Godot array (typed or untyped) to a Vec of Variants.
fn any_array(value: &Variant) -> Vec<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array.iter_shared().collect();
    }
    if let Ok(array) = value.try_to::<AnyArray>() {
        return array.iter_shared().collect();
    }
    Vec::new()
}

fn config_f64(config: &Dictionary<Variant, Variant>, key: &str, fallback: f64) -> f64 {
    config.get(key).map(|value| to_f64(&value)).unwrap_or(fallback)
}

fn config_bool(config: &Dictionary<Variant, Variant>, key: &str, fallback: bool) -> bool {
    config
        .get(key)
        .and_then(|value| value.try_to::<bool>().ok())
        .unwrap_or(fallback)
}

fn config_vec2(config: &Dictionary<Variant, Variant>, key: &str, fallback: Vector2) -> Vector2 {
    config
        .get(key)
        .and_then(|value| value.try_to::<Vector2>().ok())
        .unwrap_or(fallback)
}

fn config_rect(config: &Dictionary<Variant, Variant>, key: &str, fallback: Rect2) -> Rect2 {
    config
        .get(key)
        .and_then(|value| value.try_to::<Rect2>().ok())
        .unwrap_or(fallback)
}

fn config_array(config: &Dictionary<Variant, Variant>, key: &str) -> Vec<Variant> {
    config
        .get(key)
        .map(|value| any_array(&value))
        .unwrap_or_default()
}

fn config_vec2_array(config: &Dictionary<Variant, Variant>, key: &str) -> Vec<Vector2> {
    config_array(config, key)
        .iter()
        .filter_map(|value| value.try_to::<Vector2>().ok())
        .collect()
}

fn config_f64_array(config: &Dictionary<Variant, Variant>, key: &str) -> Vec<f64> {
    config_array(config, key)
        .iter()
        .map(|value| to_f64(value))
        .collect()
}

fn profile_f64(profile: &Option<Gd<Object>>, property: &str, fallback: f64) -> f64 {
    let Some(profile) = profile else {
        return fallback;
    };
    let value = profile.get(property);
    if value.is_nil() {
        return fallback;
    }
    to_f64(&value)
}

fn profile_vec2(profile: &Option<Gd<Object>>, property: &str, fallback: Vector2) -> Vector2 {
    let Some(profile) = profile else {
        return fallback;
    };
    profile
        .get(property)
        .try_to::<Vector2>()
        .unwrap_or(fallback)
}

fn profile_rect(profile: &Option<Gd<Object>>, property: &str, fallback: Rect2) -> Rect2 {
    let Some(profile) = profile else {
        return fallback;
    };
    profile
        .get(property)
        .try_to::<Rect2>()
        .unwrap_or(fallback)
}

fn profile_color(profile: &Option<Gd<Object>>, property: &str, fallback: Color) -> Color {
    let Some(profile) = profile else {
        return fallback;
    };
    profile
        .get(property)
        .try_to::<Color>()
        .unwrap_or(fallback)
}

fn profile_array(profile: &Option<Gd<Object>>, property: &str) -> Vec<Variant> {
    let Some(profile) = profile else {
        return Vec::new();
    };
    any_array(&profile.get(property))
}

fn dict_f64(entry: &Dictionary<Variant, Variant>, key: &str) -> f64 {
    entry.get(key).map(|value| to_f64(&value)).unwrap_or(0.0)
}

fn popup_views_of(popups: &Array<Variant>) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for popup in popups.iter_shared() {
        let Ok(entry) = popup.try_to::<Dictionary<Variant, Variant>>() else {
            continue;
        };
        let life = dict_f64(&entry, "life");
        let alpha = (life / 0.8).clamp(0.0, 1.0);
        let x = dict_f64(&entry, "x");
        let y = dict_f64(&entry, "y");
        let mut view: Dictionary<Variant, Variant> = Dictionary::new();
        view.insert("alpha", &alpha.to_variant());
        view.insert("position", &v2(x - 32.0, y.max(18.0)).to_variant());
        view.insert("text", &entry.get("text").unwrap_or_else(Variant::nil));
        view.insert("color", &entry.get("color").unwrap_or_else(Variant::nil));
        out.push(&view.to_variant());
    }
    out
}

#[godot_api]
impl VvBattleArena {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            config: Dictionary::new(),
            profile: None,
            battle: None,
        })
    }

    /// Mirrors the arena's @export values (arrays already normalised to plain).
    #[func]
    fn sync_config(&mut self, config: Dictionary<Variant, Variant>) {
        self.config = config;
    }

    #[func]
    fn set_profile(&mut self, profile: Variant) {
        self.profile = profile.try_to::<Gd<Object>>().ok();
    }

    #[func]
    fn set_battle(&mut self, battle: Variant) {
        self.battle = battle.try_to::<Gd<Object>>().ok();
    }

    fn battle_kind(&self) -> i64 {
        match &self.battle {
            Some(battle) => to_i64(&battle.get("kind")),
            None => 0,
        }
    }

    fn active_ally(&self) -> Option<i64> {
        let mut battle = self.battle.clone()?;
        Some(to_i64(&battle.call("active_ally", &[])))
    }

    #[func]
    fn uses_profile(&self, view_size: Vector2) -> bool {
        self.profile.is_some() && view_size.x >= 520.0
    }

    #[func]
    fn hero_height(&self, view_size: Vector2) -> f64 {
        if self.uses_profile(view_size) {
            return profile_f64(&self.profile, "hero_height", 0.219) * f64::from(view_size.y);
        }
        let compact = view_size.x < 520.0;
        let ratio = if compact {
            config_f64(&self.config, "hero_height_compact", 0.50)
        } else {
            config_f64(&self.config, "hero_height_tall", 0.46)
        };
        let width_ratio = if compact {
            config_f64(&self.config, "hero_width_compact", 0.25)
        } else {
            config_f64(&self.config, "hero_width_tall", 0.15)
        };
        let stage = self.stage_size(
            config_rect(&self.config, "party_bounds", full_rect()),
            view_size,
        );
        self.pixel_height(
            (f64::from(stage.y) * ratio).min(f64::from(stage.x) * width_ratio),
            config_f64(&self.config, "hero_height_cap", 56.0),
        )
    }

    /// Height for one formation slot: shared base times the per-slot
    /// perspective scale (profile-owned for a landscape battlefield).
    #[func]
    fn hero_height_at(&self, index: i64, view_size: Vector2) -> f64 {
        self.hero_height(view_size) * self.slot_scale(index, view_size)
    }

    #[func]
    fn slot_scale(&self, index: i64, view_size: Vector2) -> f64 {
        if self.uses_profile(view_size) && index >= 0 {
            let scales = profile_array(&self.profile, "party_scales");
            if let Some(value) = scales.get(index as usize) {
                return to_f64(value);
            }
        }
        let formation = config_f64_array(&self.config, "formation_scale");
        if index >= 0 {
            if let Some(value) = formation.get(index as usize) {
                return *value;
            }
        }
        1.0
    }

    #[func]
    fn enemy_height(&self, view_size: Vector2) -> f64 {
        if self.uses_profile(view_size) {
            let boss = self.battle.is_some()
                && BOSS_PRESENTATION_KINDS.contains(&self.battle_kind());
            let ratio = if boss {
                profile_f64(&self.profile, "boss_height", 0.39)
            } else {
                profile_f64(&self.profile, "regular_enemy_height", 0.24)
            };
            return (ratio * f64::from(view_size.y))
                .min(f64::from(view_size.x) * profile_f64(&self.profile, "enemy_width_ratio", 0.24));
        }
        let proportional = if self.battle.is_some() && self.battle_kind() == 0 {
            config_f64(&self.config, "slime_height_ratio", 0.49)
        } else {
            config_f64(&self.config, "enemy_height_ratio", 0.75)
        };
        let stage = self.stage_size(
            config_rect(&self.config, "enemy_bounds", full_rect()),
            view_size,
        );
        self.pixel_height(
            (f64::from(stage.y) * proportional).min(f64::from(stage.x) * config_f64(&self.config, "enemy_width_ratio", 0.36)),
            config_f64(&self.config, "enemy_height_cap", 72.0),
        )
    }

    #[func]
    fn enemy_center(&self, view_size: Vector2) -> Vector2 {
        if self.uses_profile(view_size) {
            return self.clamp_actor(
                profile_vec2(&self.profile, "enemy_anchor", v2(0.72, 0.82)) * view_size,
                view_size,
            );
        }
        let area = self.region(
            config_rect(&self.config, "enemy_bounds", full_rect()),
            view_size,
        );
        let anchor = if view_size.x < 520.0 {
            config_vec2(&self.config, "enemy_anchor_compact", v2(0.74, 0.92))
        } else {
            config_vec2(&self.config, "enemy_anchor", v2(0.74, 0.83))
        };
        area.position + anchor * area.size
    }

    #[func]
    fn ally_marker(&self, index: i64, view_size: Vector2, turn_steps: PackedFloat32Array) -> Vector2 {
        let mut point = self.rest_ally_marker(index, view_size);
        if self.uses_profile(view_size) {
            if index >= 0 {
                if let Some(step) = turn_steps.get(index as usize) {
                    point += profile_vec2(&self.profile, "active_step", Vector2::ZERO)
                        * view_size
                        * step;
                }
            }
            return self.clamp_actor(point, view_size);
        }
        let active_step = config_vec2(&self.config, "active_step", Vector2::ZERO);
        if active_step != Vector2::ZERO
            && self.battle.is_some()
            && self.active_ally() == Some(index)
        {
            point += active_step
                * self.stage_size(
                    config_rect(&self.config, "party_bounds", full_rect()),
                    view_size,
                );
        }
        point
    }

    #[func]
    fn rest_ally_marker(&self, index: i64, view_size: Vector2) -> Vector2 {
        if self.uses_profile(view_size) {
            let offsets = profile_array(&self.profile, "party_offsets");
            if !offsets.is_empty() {
                let slot = index.clamp(0, offsets.len() as i64 - 1) as usize;
                let anchor = profile_vec2(&self.profile, "party_anchor", v2(0.278, 0.8125));
                return self.clamp_actor((anchor + to_vec2(&offsets[slot])) * view_size, view_size);
            }
        }
        // Legacy 2x2 staggered formation, all feet grounded.
        let formation = config_vec2_array(&self.config, "formation_points");
        if formation.is_empty() {
            return Vector2::ZERO;
        }
        let area = self.region(
            config_rect(&self.config, "party_bounds", full_rect()),
            view_size,
        );
        let slot = index.clamp(0, formation.len() as i64 - 1) as usize;
        let mut point = area.position + formation[slot] * area.size;
        if view_size.x >= 520.0 {
            point += config_vec2(&self.config, "wide_formation_offset", v2(0.28, -0.04))
                * area.size;
        }
        point
    }

    #[func]
    fn region(&self, bounds: Rect2, view_size: Vector2) -> Rect2 {
        Rect2::new(bounds.position * view_size, bounds.size * view_size)
    }

    #[func]
    fn stage_size(&self, bounds: Rect2, view_size: Vector2) -> Vector2 {
        bounds.size * view_size
    }

    #[func]
    fn pixel_height(&self, target: f64, logical: f64) -> f64 {
        if !config_bool(&self.config, "integer_scale_snap", true) {
            return target;
        }
        let factor = target / logical;
        if factor >= 2.0 {
            factor.floor() * logical
        } else {
            target
        }
    }

    /// Hard composition constraint: an actor's feet stay inside the profile's
    /// ground depth band and HUD-safe rectangle, whatever the tuning says.
    #[func]
    fn clamp_actor(&self, point: Vector2, view_size: Vector2) -> Vector2 {
        let safe = profile_rect(
            &self.profile,
            "actor_safe_rect",
            Rect2::new(v2(0.06, 0.02), v2(0.84, 0.92)),
        );
        let ground = profile_vec2(
            &self.profile,
            "ground_depth",
            v2(0.78, 0.85),
        );
        let mut point = point;
        point.x = point
            .x
            .clamp(safe.position.x * view_size.x, safe.end().x * view_size.x);
        let top = ground.x.max(safe.position.y) * view_size.y;
        let bottom = ground.y.min(safe.end().y) * view_size.y;
        point.y = point.y.clamp(top, bottom);
        point
    }

    #[func]
    fn scaled_silhouette(&self, bounds: Rect2, feet: Vector2, factor: f64, flip_h: bool) -> Rect2 {
        let mut bounds = bounds;
        if flip_h {
            bounds.position.x = -bounds.end().x;
        }
        Rect2::new(
            feet + bounds.position * factor as f32,
            bounds.size * factor as f32,
        )
    }

    #[func]
    fn hero_visual_bounds(
        &self,
        index: i64,
        silhouette: Rect2,
        flip_h: bool,
        view_size: Vector2,
    ) -> Rect2 {
        self.scaled_silhouette(
            silhouette,
            self.rest_ally_marker(index, view_size),
            self.hero_height_at(index, view_size) / 128.0,
            flip_h,
        )
    }

    #[func]
    fn party_visual_bounds(
        &self,
        silhouettes: Array<Variant>,
        flip_h: bool,
        view_size: Vector2,
    ) -> Rect2 {
        let first = silhouettes
            .get(0)
            .and_then(|value| value.try_to::<Rect2>().ok())
            .unwrap_or_else(|| Rect2::new(Vector2::ZERO, Vector2::ZERO));
        let mut box_ = self.hero_visual_bounds(0, first, flip_h, view_size);
        for index in 1..silhouettes.len() {
            let silhouette = silhouettes
                .get(index)
                .and_then(|value| value.try_to::<Rect2>().ok())
                .unwrap_or_else(|| Rect2::new(Vector2::ZERO, Vector2::ZERO));
            box_ = box_.merge(self.hero_visual_bounds(index as i64, silhouette, flip_h, view_size));
        }
        if self.uses_profile(view_size) {
            let step = profile_vec2(&self.profile, "active_step", Vector2::ZERO) * view_size;
            box_ = box_.merge(Rect2::new(box_.position + step, box_.size));
        }
        box_
    }

    #[func]
    fn enemy_visual_bounds(
        &self,
        enemy_slot_present: bool,
        kind: i64,
        boss_kind: i64,
        bat_kind: i64,
        boss_silhouette: Rect2,
        bat_silhouette: Rect2,
        static_silhouettes: Array<Variant>,
        flip_h: bool,
        view_size: Vector2,
    ) -> Rect2 {
        let center = self.enemy_center(view_size);
        let height = self.enemy_height(view_size);
        if enemy_slot_present && kind == boss_kind {
            return self.scaled_silhouette(boss_silhouette, center, height / 192.0, flip_h);
        }
        if enemy_slot_present && kind == bat_kind {
            return self.scaled_silhouette(bat_silhouette, center, height / 96.0, flip_h);
        }
        if static_silhouettes.is_empty() {
            return Rect2::new(Vector2::ZERO, Vector2::ZERO);
        }
        let index = kind.clamp(0, static_silhouettes.len() as i64 - 1) as usize;
        let silhouette = static_silhouettes
            .get(index)
            .and_then(|value| value.try_to::<Rect2>().ok())
            .unwrap_or_else(|| Rect2::new(Vector2::ZERO, Vector2::ZERO));
        self.scaled_silhouette(silhouette, center, height / 72.0, flip_h)
    }

    #[func]
    fn lunge_offset(&self, attack_time: f64, view_size: Vector2) -> f64 {
        let distance = if self.uses_profile(view_size) {
            profile_f64(&self.profile, "attack_step", 0.019) * f64::from(view_size.x)
        } else {
            22.0
        };
        distance * attack_time
    }

    #[func]
    fn recoil_offset(&self, hit_flash: f64, reduced: bool) -> f64 {
        if reduced {
            0.0
        } else {
            7.0 * hit_flash
        }
    }

    /// Ground contact of an ally: horizontal authored motion plus the attack
    /// lunge; vertical bob is deliberately ignored.
    #[func]
    fn ally_shadow_point(
        &self,
        index: i64,
        motion_offset_x: f64,
        attack_actor: i64,
        attack_time: f64,
        view_size: Vector2,
    ) -> Vector2 {
        let mut feet = self.rest_ally_marker(index, view_size);
        feet.x += motion_offset_x as f32;
        if index == attack_actor && attack_time > 0.0 {
            feet.x += self.lunge_offset(attack_time, view_size) as f32;
        }
        feet
    }

    /// Ground contact of the foe including its impact recoil.
    #[func]
    fn enemy_shadow_point(
        &self,
        motion_offset_x: f64,
        hit_flash: f64,
        reduced: bool,
        view_size: Vector2,
    ) -> Vector2 {
        let mut feet = self.enemy_center(view_size);
        feet.x += motion_offset_x as f32;
        feet.x += self.recoil_offset(hit_flash, reduced) as f32;
        feet
    }

    /// Ages the popup list: life decays, the text rises unless reduced motion
    /// is on, and dead entries are dropped.
    #[func]
    fn popup_step(popups: Array<Variant>, delta: f64, reduced: bool) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for popup in popups.iter_shared() {
            let Ok(mut entry) = popup.try_to::<Dictionary<Variant, Variant>>() else {
                continue;
            };
            let life = dict_f64(&entry, "life") - delta;
            entry.insert("life", &life.to_variant());
            if !reduced {
                let y = dict_f64(&entry, "y") - delta * 28.0;
                entry.insert("y", &y.to_variant());
            }
            if life > 0.0 {
                out.push(&entry.to_variant());
            }
        }
        out
    }

    #[func]
    fn popup_views(popups: Array<Variant>) -> Array<Variant> {
        popup_views_of(&popups)
    }

    /// Back-to-front ally order by actual ground contact (y, then x).
    #[func]
    fn draw_order(markers: Array<Variant>) -> Array<Variant> {
        let points: Vec<Vector2> = markers
            .iter_shared()
            .filter_map(|value| value.try_to::<Vector2>().ok())
            .collect();
        let mut order: Vec<usize> = (0..points.len()).collect();
        order.sort_by(|a, b| {
            let pa = points[*a];
            let pb = points[*b];
            if !is_equal_approx(f64::from(pa.y), f64::from(pb.y)) {
                return pa.y.partial_cmp(&pb.y).unwrap_or(Ordering::Equal);
            }
            pa.x.partial_cmp(&pb.x).unwrap_or(Ordering::Equal)
        });
        order.into_iter().map(|index| (index as i64).to_variant()).collect()
    }

    /// Soft stacked falloff for the contact shadow: a wide penumbra fading to
    /// a small core instead of one opaque disc.
    #[func]
    fn shadow_rings(&self, radius: f64, color: Color) -> Array<Variant> {
        let alpha = (f64::from(color.a) * config_f64(&self.config, "shadow_strength", 1.0))
            .clamp(0.0, 1.0);
        let radius = radius * config_f64(&self.config, "shadow_radius_scale", 1.0);
        let rings = 4;
        let mut out = Array::<Variant>::new();
        for i in 0..rings {
            let t = i as f64 / (rings - 1) as f64;
            let ring_radius = radius * (1.1 + (0.45 - 1.1) * t);
            let ring_alpha = alpha * (0.10 + (0.34 - 0.10) * t);
            let mut ring: Dictionary<Variant, Variant> = Dictionary::new();
            ring.insert("radius", &ring_radius.to_variant());
            ring.insert("color", &Color::from_rgba(color.r, color.g, color.b, ring_alpha as f32).to_variant());
            out.push(&ring.to_variant());
        }
        out
    }

    /// Ground-haze and edge-vignette bands for `paint_atmosphere`, as vertex
    /// colour polygons the caller feeds to draw_polygon.
    #[func]
    fn atmosphere_bands(&self, view_size: Vector2) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        let strength = config_f64(&self.config, "atmosphere_strength", 0.0);
        if strength <= 0.0 {
            return out;
        }
        let s = strength.clamp(0.0, 1.5);
        let uses_profile = self.uses_profile(view_size);
        let shade = if uses_profile {
            profile_color(&self.profile, "ground_grade", Color::from_rgba(0.014, 0.04, 0.06, 0.14))
        } else {
            Color::from_rgba(0.012, 0.03, 0.045, 0.20)
        };
        let top = f64::from(view_size.y)
            * if uses_profile {
                profile_f64(&self.profile, "ground_horizon", 0.66)
            } else {
                0.52
            };
        let mut points = PackedVector2Array::new();
        points.push(v2(0.0, top));
        points.push(v2(view_size.x, top));
        points.push(v2(view_size.x, view_size.y));
        points.push(v2(0.0, view_size.y));
        let mut colors = PackedColorArray::new();
        colors.push(Color::from_rgba(shade.r, shade.g, shade.b, 0.0));
        colors.push(Color::from_rgba(shade.r, shade.g, shade.b, 0.0));
        colors.push(Color::from_rgba(shade.r, shade.g, shade.b, shade.a * s as f32));
        colors.push(Color::from_rgba(shade.r, shade.g, shade.b, shade.a * s as f32));
        let mut haze: Dictionary<Variant, Variant> = Dictionary::new();
        haze.insert("points", &points.to_variant());
        haze.insert("colors", &colors.to_variant());
        out.push(&haze.to_variant());

        let edge = Color::from_rgba(0.008, 0.02, 0.032, 1.0);
        let band = 10.0f64.max(f64::from(view_size.x) * 0.02);
        let mut left_points = PackedVector2Array::new();
        left_points.push(v2(0.0, 0.0));
        left_points.push(v2(band, 0.0));
        left_points.push(v2(band, view_size.y));
        left_points.push(v2(0.0, view_size.y));
        let mut left_colors = PackedColorArray::new();
        left_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.18 * s as f32));
        left_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.0));
        left_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.0));
        left_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.18 * s as f32));
        let mut left: Dictionary<Variant, Variant> = Dictionary::new();
        left.insert("points", &left_points.to_variant());
        left.insert("colors", &left_colors.to_variant());
        out.push(&left.to_variant());

        let mut right_points = PackedVector2Array::new();
        right_points.push(v2(f64::from(view_size.x) - band, 0.0));
        right_points.push(v2(view_size.x, 0.0));
        right_points.push(v2(view_size.x, view_size.y));
        right_points.push(v2(f64::from(view_size.x) - band, view_size.y));
        let mut right_colors = PackedColorArray::new();
        right_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.0));
        right_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.18 * s as f32));
        right_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.18 * s as f32));
        right_colors.push(Color::from_rgba(edge.r, edge.g, edge.b, 0.0));
        let mut right: Dictionary<Variant, Variant> = Dictionary::new();
        right.insert("points", &right_points.to_variant());
        right.insert("colors", &right_colors.to_variant());
        out.push(&right.to_variant());
        out
    }

    /// Pixel rect (`origin`, rounded `size`) for a static art texture.
    #[func]
    fn art_rect(tex_size: Vector2, feet: Vector2, height: f64) -> Dictionary<Variant, Variant> {
        let scale_factor = height / f64::from(tex_size.y.max(1.0));
        let art_size = tex_size * scale_factor as f32;
        let anchor = (feet + v2(0.0, 2.0 * scale_factor)).round();
        let origin = (anchor - v2(art_size.x * 0.5, art_size.y)).round();
        let mut out = Dictionary::new();
        out.insert("origin", &origin.to_variant());
        out.insert("size", &art_size.round().to_variant());
        out
    }

    /// Placement for an authored Sprite2D: local position (relative to its
    /// parent), sprite scale and the rounded visible size.
    #[func]
    fn sync_art(
        tex_size: Vector2,
        feet: Vector2,
        height: f64,
        base: Vector2,
        flip: bool,
    ) -> Dictionary<Variant, Variant> {
        let scale_factor = height / f64::from(tex_size.y.max(1.0));
        let art_size = tex_size * scale_factor as f32;
        let anchor = (feet + v2(0.0, 2.0 * scale_factor)).round();
        let origin = (anchor - v2(art_size.x * 0.5, art_size.y)).round();
        let rounded = art_size.round();
        let mut out = Dictionary::new();
        out.insert(
            "position",
            &(origin - base + v2(if flip { rounded.x } else { 0.0 }, 0.0)).to_variant(),
        );
        out.insert(
            "scale",
            &v2(
                rounded.x / tex_size.x.max(1.0),
                rounded.y / tex_size.y.max(1.0),
            )
            .to_variant(),
        );
        out.insert("size", &rounded.to_variant());
        out
    }

    /// Ally art tint: downed grey, back-row depth tint otherwise, then the
    /// regional light grade.
    #[func]
    fn hero_tint(
        &self,
        index: i64,
        downed: bool,
        regional_grade: Color,
        has_regional: bool,
        view_size: Vector2,
    ) -> Color {
        let mut tint = if downed {
            Color::from_rgba(0.44, 0.44, 0.50, 0.76)
        } else {
            Color::WHITE
        };
        if !downed {
            let factor = self.slot_scale(index, view_size);
            let weight = ((1.0 - factor) * 2.4).clamp(0.0, 0.5);
            tint = Color::WHITE.lerp(
                config_vec2_color(&self.config, "back_row_tint", Color::from_rgba(0.80, 0.87, 0.97, 1.0)),
                weight,
            );
        }
        if has_regional {
            tint *= regional_grade;
        }
        tint
    }

    /// Foe art tint: break-recovery wash, regional grade, faded when defeated.
    #[func]
    fn enemy_tint(
        &self,
        break_recovery: bool,
        regional_grade: Color,
        has_regional: bool,
        enemy_hp: i64,
    ) -> Color {
        let mut tint = if break_recovery {
            Color::from_rgba(0.72, 0.79, 0.86, 0.91)
        } else {
            Color::WHITE
        };
        if has_regional {
            tint *= regional_grade;
        }
        if enemy_hp <= 0 {
            tint.a = 0.27;
        }
        tint
    }

    /// Stage-aspect crop of the legacy backdrop, favouring the ground so feet
    /// remain readable.
    #[func]
    fn crop_backdrop(original: Vector2, target: Vector2) -> Rect2 {
        let target_ratio = target.x / target.y;
        let mut crop = original;
        if original.x / original.y > target_ratio {
            crop.x = original.y * target_ratio;
        } else {
            crop.y = original.x / target_ratio;
        }
        let offset = (original - crop) * v2(0.5, 0.66);
        Rect2::new(offset, crop)
    }

    /// `StringName("equipment:%d" % value)`, used when binding actor slots.
    #[func]
    fn equipment_visual_id(value: i64) -> StringName {
        StringName::from(format!("equipment:{value}").as_str())
    }

    /// Per-slot turn-step easing toward the acting ally (1.0) or rest (0.0).
    /// Reduced motion snaps instead of easing.
    #[func]
    fn turn_steps(
        current: PackedFloat32Array,
        acting: i64,
        delta: f64,
        step_seconds: f64,
        reduced: bool,
    ) -> PackedFloat32Array {
        let step_delta = delta / step_seconds.max(0.001);
        let mut out = current;
        for index in 0..out.len() {
            let target = if index as i64 == acting { 1.0 } else { 0.0 };
            let value = if reduced {
                target
            } else {
                move_toward(f64::from(out.get(index).unwrap_or(0.0)), target, step_delta)
            };
            out.as_mut_slice()[index] = value as f32;
        }
        out
    }

    /// Ring colour used by the legacy active-ally indicator.
    #[func]
    fn active_ring_color() -> Color {
        ACTIVE_RING_COLOR
    }
}

fn move_toward(from: f64, to: f64, delta: f64) -> f64 {
    let difference = to - from;
    if difference.abs() <= delta {
        to
    } else {
        from + difference.signum() * delta
    }
}

fn to_vec2(value: &Variant) -> Vector2 {
    value.try_to::<Vector2>().unwrap_or(Vector2::ZERO)
}

fn config_vec2_color(
    config: &Dictionary<Variant, Variant>,
    key: &str,
    fallback: Color,
) -> Color {
    config
        .get(key)
        .and_then(|value| value.try_to::<Color>().ok())
        .unwrap_or(fallback)
}
