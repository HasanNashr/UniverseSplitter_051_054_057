use godot::prelude::*;

/// Pure helpers behind `tests/world/run_movement_zone_tests.gd`.
///
/// The runner stays in GDScript: it owns every check and the golden values.
/// This class only carries the arithmetic the checks feed on - wind addition,
/// the wall-normal projection and the ice momentum loops. Constants such as
/// WALK_SPEED, ICE_SPRINT_SPEED or the friction stay in the GDScript file and
/// are passed in, so no tuning value is duplicated here.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRunMovementZoneTests {
    base: Base<RefCounted>,
}

fn length_squared(value: Vector2) -> f32 {
    value.x * value.x + value.y * value.y
}

fn length(value: Vector2) -> f32 {
    length_squared(value).sqrt()
}

/// Godot `Vector2.normalized()`: a zero vector stays zero.
fn normalized(value: Vector2) -> Vector2 {
    let len = length(value);
    if len == 0.0 {
        return Vector2::ZERO;
    }
    Vector2::new(value.x / len, value.y / len)
}

/// One ice step, mirroring PlayerMover.ice_velocity: keep momentum, blend
/// toward the input target with the grip factor, decay without input.
fn ice_step(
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

#[godot_api]
impl VvRunMovementZoneTests {
    /// Adds a constant wind/current force to an intended motion.
    #[func]
    fn with_wind(motion: Vector2, wind: Vector2) -> Vector2 {
        motion + wind
    }

    /// Removes the velocity component that points into an axis-aligned wall.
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

    /// One ice step with the legacy blend.
    #[func]
    fn ice_step(
        velocity: Vector2,
        dir: Vector2,
        sprinting: bool,
        ice_walk_speed: f64,
        ice_sprint_speed: f64,
        friction: f64,
    ) -> Vector2 {
        ice_step(
            velocity,
            dir,
            sprinting,
            ice_walk_speed,
            ice_sprint_speed,
            friction,
        )
    }

    /// Slide without input until the momentum stops (or the guard runs out).
    /// Returns {"velocity": Vector2, "steps": int}.
    #[func]
    fn ice_slide(
        velocity: Vector2,
        ice_walk_speed: f64,
        ice_sprint_speed: f64,
        friction: f64,
        max_steps: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut next = velocity;
        let mut steps = 0_i64;
        while length(next) > 0.0 && steps < max_steps {
            next = ice_step(
                next,
                Vector2::ZERO,
                false,
                ice_walk_speed,
                ice_sprint_speed,
                friction,
            );
            steps += 1;
        }
        let mut out = Dictionary::new();
        out.insert("velocity", &next.to_variant());
        out.insert("steps", &steps.to_variant());
        out
    }

    /// Drive the ice from rest for a fixed number of ticks with one input.
    #[func]
    fn ice_drive(
        dir: Vector2,
        sprinting: bool,
        steps: i64,
        ice_walk_speed: f64,
        ice_sprint_speed: f64,
        friction: f64,
    ) -> Vector2 {
        let mut velocity = Vector2::ZERO;
        for _ in 0..steps.max(0) {
            velocity = ice_step(
                velocity,
                dir,
                sprinting,
                ice_walk_speed,
                ice_sprint_speed,
                friction,
            );
        }
        velocity
    }
}
