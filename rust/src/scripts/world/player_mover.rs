use godot::prelude::*;

/// Pure movement, collision, stamina and camera math behind PlayerMover.
///
/// The GDScript file stays the API: it owns the tuning constants and the
/// public aliases read from GameTuning and passes them in. This helper only
/// mirrors the legacy arithmetic (`real_t` is 32-bit, GDScript `float` is
/// 64-bit), so no Node, no clock and no IO is involved.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvPlayerMover {
    base: Base<RefCounted>,
}

fn v2(x: f32, y: f32) -> Vector2 {
    Vector2::new(x, y)
}

/// Godot `CLAMP` macro semantics: when min > max the min bound wins.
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

/// Godot `MAX` macro on components.
fn vec_max(value: Vector2, with: Vector2) -> Vector2 {
    v2(
        if value.x > with.x { value.x } else { with.x },
        if value.y > with.y { value.y } else { with.y },
    )
}

fn length_squared(value: Vector2) -> f32 {
    value.x * value.x + value.y * value.y
}

fn length(value: Vector2) -> f32 {
    length_squared(value).sqrt()
}

fn distance_to(from: Vector2, to: Vector2) -> f32 {
    length(to - from)
}

/// Godot `Vector2.normalized()`: a zero vector stays zero.
fn normalized(value: Vector2) -> Vector2 {
    let len = length(value);
    if len == 0.0 {
        return Vector2::ZERO;
    }
    v2(value.x / len, value.y / len)
}

fn to_bool(value: &Variant) -> bool {
    if let Ok(flag) = value.try_to::<bool>() {
        return flag;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value != 0;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value != 0.0;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.len() > 0;
    }
    false
}

/// `bool(solid.call(px, py))` for the collision predicate.
fn callable_bool(solid: &Callable, px: f32, py: f32) -> bool {
    let mut args = Array::<Variant>::new();
    args.push(&(px as f64).to_variant());
    args.push(&(py as f64).to_variant());
    to_bool(&solid.callv(&args.upcast_any_array()))
}

fn hits_wall(pos: Vector2, solid: &Callable, box_min: Vector2, box_max: Vector2) -> bool {
    let corners = [
        pos + box_min,
        v2(pos.x + box_max.x, pos.y + box_min.y),
        v2(pos.x + box_min.x, pos.y + box_max.y),
        pos + box_max,
    ];
    for corner in corners {
        if callable_bool(solid, corner.x, corner.y) {
            return true;
        }
    }
    false
}

#[godot_api]
impl VvPlayerMover {
    /// Legacy input mask bits -> direction vector (the bit values stay in GDScript).
    #[func]
    fn dir_from_mask(mask: i64, btn_up: i64, btn_down: i64, btn_left: i64, btn_right: i64) -> Vector2 {
        let mut x = 0_i32;
        let mut y = 0_i32;
        if mask & btn_right != 0 {
            x += 1;
        }
        if mask & btn_left != 0 {
            x -= 1;
        }
        if mask & btn_down != 0 {
            y += 1;
        }
        if mask & btn_up != 0 {
            y -= 1;
        }
        v2(x as f32, y as f32)
    }

    /// velocity = normalize(input) * (sprinting ? sprint : walk)
    #[func]
    fn velocity(dir: Vector2, sprinting: bool, walk_speed: f64, sprint_speed: f64) -> Vector2 {
        if (length_squared(dir) as f64) < 0.000001 {
            return Vector2::ZERO;
        }
        let speed = if sprinting { sprint_speed } else { walk_speed };
        normalized(dir) * (speed as f32)
    }

    /// One stamina tick. Sprint may start at >= start_min and continues while > 0.
    /// Returns {"stamina": float, "sprinting": bool}.
    #[func]
    fn tick_stamina(
        stamina: f64,
        sprint_held: bool,
        was_sprinting: bool,
        sprint_start_min: f64,
        sprint_drain: f64,
        stamina_max: f64,
        stamina_regen: f64,
    ) -> Dictionary<Variant, Variant> {
        let mut sprinting = false;
        if sprint_held {
            if was_sprinting {
                sprinting = stamina > 0.0;
            } else {
                sprinting = stamina >= sprint_start_min;
            }
        }
        let next = if sprinting {
            (stamina - sprint_drain).max(0.0)
        } else {
            (stamina + stamina_regen).min(stamina_max)
        };
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("stamina", &next.to_variant());
        out.insert("sprinting", &sprinting.to_variant());
        out
    }

    /// Any solid corner of the [box_min, box_max] box blocks.
    #[func]
    fn hits_wall(pos: Vector2, solid: Callable, box_min: Vector2, box_max: Vector2) -> bool {
        hits_wall(pos, &solid, box_min, box_max)
    }

    /// Legacy axis order: X first, then Y with the resolved X (wall sliding).
    #[func]
    fn move_with_collision(
        pos: Vector2,
        motion: Vector2,
        solid: Callable,
        box_min: Vector2,
        box_max: Vector2,
    ) -> Vector2 {
        let mut out = pos;
        if motion.x != 0.0 {
            let nx = out.x + motion.x;
            if !hits_wall(v2(nx, out.y), &solid, box_min, box_max) {
                out.x = nx;
            }
        }
        if motion.y != 0.0 {
            let ny = out.y + motion.y;
            if !hits_wall(v2(out.x, ny), &solid, box_min, box_max) {
                out.y = ny;
            }
        }
        out
    }

    /// cam = clamp(center - view / 2, 0, map_px - view)
    #[func]
    fn camera_target(center: Vector2, map_px: Vector2, cam_view: Vector2) -> Vector2 {
        let upper = vec_max(map_px - cam_view, Vector2::ZERO);
        let half = v2(cam_view.x * 0.5, cam_view.y * 0.5);
        vec_clamp(center - half, Vector2::ZERO, upper)
    }

    /// cam += (target - cam) * lerp, snapped when closer than snap px.
    #[func]
    fn camera_follow(cam: Vector2, target: Vector2, cam_lerp: f64, cam_snap: f64) -> Vector2 {
        let next = cam + (target - cam) * (cam_lerp as f32);
        if (distance_to(next, target) as f64) < cam_snap {
            return target;
        }
        next
    }

    #[func]
    fn with_wind(motion: Vector2, wind: Vector2) -> Vector2 {
        motion + wind
    }

    /// One ice step: keeps momentum, blends toward the input with a grip
    /// factor and decays toward zero without input.
    #[func]
    fn ice_velocity(
        velocity: Vector2,
        dir: Vector2,
        sprinting: bool,
        ice_walk_speed: f64,
        ice_sprint_speed: f64,
        friction: f64,
    ) -> Vector2 {
        let speed = if sprinting {
            ice_sprint_speed
        } else {
            ice_walk_speed
        };
        let target = normalized(dir) * (speed as f32);
        let next = velocity * (friction as f32) + target * ((1.0 - friction) as f32);
        if (length_squared(target) as f64) < 0.000001 && (length(next) as f64) < 0.05 {
            return Vector2::ZERO;
        }
        next
    }

    #[func]
    fn project_on_normal(velocity: Vector2, blocked_x: bool, blocked_y: bool) -> Vector2 {
        let mut out = velocity;
        if blocked_x {
            out.x = 0.0;
        }
        if blocked_y {
            out.y = 0.0;
        }
        out
    }

    /// Centre a fixed-aspect logical rect inside a real viewport (letterbox).
    #[func]
    fn fit_rect(viewport: Vector2, logical: Vector2) -> Rect2 {
        if viewport.x <= 0.0 || viewport.y <= 0.0 || logical.x <= 0.0 || logical.y <= 0.0 {
            return Rect2::new(Vector2::ZERO, logical);
        }
        let scale =
            (viewport.x as f64 / logical.x as f64).min(viewport.y as f64 / logical.y as f64);
        let size = logical * (scale as f32);
        Rect2::new((viewport - size) * 0.5, size)
    }
}
