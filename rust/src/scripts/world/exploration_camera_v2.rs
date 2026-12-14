use godot::prelude::*;

/// Framing state behind ExplorationCameraV2.
///
/// The Camera2D stays a GDScript node: it owns the exported tuning and
/// applies the resulting position. This helper owns the smoothing state
/// (top-left, last centre/view, look-ahead, movement grace, platform latch)
/// and returns the clamped top-left plus the rounded camera position.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvExplorationCameraV2 {
    base: Base<RefCounted>,
    top_left: Vector2,
    last_center: Vector2,
    last_view: Vector2,
    look_ahead: Vector2,
    movement_grace_left: f64,
    platform_reduced: bool,
}

fn v2(x: f32, y: f32) -> Vector2 {
    Vector2::new(x, y)
}

fn clamp_component(value: f32, min: f32, max: f32) -> f32 {
    if value < min {
        min
    } else if value > max {
        max
    } else {
        value
    }
}

fn vec_clamp(value: Vector2, min: Vector2, max: Vector2) -> Vector2 {
    v2(
        clamp_component(value.x, min.x, max.x),
        clamp_component(value.y, min.y, max.y),
    )
}

fn vec_max(value: Vector2, with: Vector2) -> Vector2 {
    v2(
        if value.x > with.x { value.x } else { with.x },
        if value.y > with.y { value.y } else { with.y },
    )
}

fn distance_squared(a: Vector2, b: Vector2) -> f32 {
    let dx = a.x - b.x;
    let dy = a.y - b.y;
    dx * dx + dy * dy
}

fn normalized(value: Vector2) -> Vector2 {
    let len = (value.x * value.x + value.y * value.y).sqrt();
    if len == 0.0 {
        return Vector2::ZERO;
    }
    v2(value.x / len, value.y / len)
}

/// Godot `Vector2.lerp`: from + (to - from) * weight, componentwise in real_t.
fn vec_lerp(from: Vector2, to: Vector2, weight: f32) -> Vector2 {
    v2(
        from.x + (to.x - from.x) * weight,
        from.y + (to.y - from.y) * weight,
    )
}

#[godot_api]
impl VvExplorationCameraV2 {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            top_left: Vector2::ZERO,
            last_center: Vector2::ZERO,
            last_view: Vector2::ZERO,
            look_ahead: Vector2::ZERO,
            movement_grace_left: 0.0,
            platform_reduced: false,
        })
    }

    /// One `follow_exploration` step. `platform_reduced` and `session_reduced`
    /// come from VfMotion/VfTheme; the platform value is latched exactly like
    /// the original private field. Returns {"top_left", "position"}.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn follow(
        &mut self,
        center: Vector2,
        facing: Vector2,
        view_size: Vector2,
        map_size: Vector2,
        delta: f64,
        reset: bool,
        look_ahead_pixels: f64,
        follow_rate: f64,
        look_ahead_rate: f64,
        teleport_threshold: f64,
        movement_grace_seconds: f64,
        platform_reduced: bool,
        session_reduced: bool,
    ) -> Dictionary<Variant, Variant> {
        let teleported = (distance_squared(center, self.last_center) as f64)
            > teleport_threshold * teleport_threshold;
        let snap = reset || view_size != self.last_view || teleported;
        if reset || self.last_view == Vector2::ZERO {
            self.platform_reduced = platform_reduced;
        }
        let reduced = self.platform_reduced || session_reduced;
        let moving = (distance_squared(center, self.last_center) as f64) > 0.001;
        let bounds = vec_max(map_size - view_size, Vector2::ZERO);
        if snap || reduced {
            self.look_ahead = Vector2::ZERO;
            self.movement_grace_left = 0.0;
            self.top_left = vec_clamp(
                center - v2(view_size.x * 0.5, view_size.y * 0.5),
                Vector2::ZERO,
                bounds,
            );
        } else {
            self.movement_grace_left = if moving {
                movement_grace_seconds
            } else {
                (self.movement_grace_left - delta).max(0.0)
            };
            let desired_offset = if moving || self.movement_grace_left > 0.0 {
                normalized(facing) * (look_ahead_pixels as f32)
            } else {
                Vector2::ZERO
            };
            let ahead_weight = (1.0 - (-look_ahead_rate * delta).exp()) as f32;
            self.look_ahead = vec_lerp(self.look_ahead, desired_offset, ahead_weight);
            let target = vec_clamp(
                center + self.look_ahead - v2(view_size.x * 0.5, view_size.y * 0.5),
                Vector2::ZERO,
                bounds,
            );
            let follow_weight = (1.0 - (-follow_rate * delta).exp()) as f32;
            self.top_left = vec_lerp(self.top_left, target, follow_weight);
            if (distance_squared(self.top_left, target) as f64) < 0.0625 {
                self.top_left = target;
            }
        }
        self.last_center = center;
        self.last_view = view_size;
        let position = v2(
            (self.top_left.x + view_size.x * 0.5).round(),
            (self.top_left.y + view_size.y * 0.5).round(),
        );
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("top_left", &self.top_left.to_variant());
        out.insert("position", &position.to_variant());
        out
    }
}
