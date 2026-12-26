use godot::prelude::*;

/// Layout and HUD read-model for BattleInterfaceV2.
///
/// The node owns the control tree, tweens and anchors; this helper owns the
/// arithmetic: responsive predicates, the enemy/result text model, the wide
/// and compact placements, target marker positions and the camera poses.
/// Every function is pure so the GDScript shim can keep its `_gd_` fallback.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleInterfaceV2 {
    base: Base<RefCounted>,
}

/// GDScript `clampf`: value below min -> min, above max -> max.
fn clampf(value: f64, min: f64, max: f64) -> f64 {
    if value < min {
        min
    } else if value > max {
        max
    } else {
        value
    }
}

fn get_f64(input: &Dictionary<Variant, Variant>, key: &str) -> f64 {
    input
        .get(key)
        .map(|value| value.try_to::<f64>().unwrap_or(0.0))
        .unwrap_or(0.0)
}

fn get_bool(input: &Dictionary<Variant, Variant>, key: &str) -> bool {
    input
        .get(key)
        .map(|value| value.try_to::<bool>().unwrap_or(false))
        .unwrap_or(false)
}

fn get_vec2(input: &Dictionary<Variant, Variant>, key: &str) -> Vector2 {
    input
        .get(key)
        .and_then(|value| value.try_to::<Vector2>().ok())
        .unwrap_or(Vector2::new(0.0, 0.0))
}

fn get_rect2(input: &Dictionary<Variant, Variant>, key: &str) -> Rect2 {
    input
        .get(key)
        .and_then(|value| value.try_to::<Rect2>().ok())
        .unwrap_or(Rect2::new(Vector2::new(0.0, 0.0), Vector2::new(0.0, 0.0)))
}

#[godot_api]
impl VvBattleInterfaceV2 {
    #[func]
    fn is_slim_landscape(x: f64, y: f64, slim_height: f64) -> bool {
        x >= 600.0 && x > y && y < slim_height
    }

    #[func]
    fn is_narrow(size: Vector2, stacked_width: f64, slim_landscape: bool) -> bool {
        size.y as f64 > size.x as f64 || ((size.x as f64) < stacked_width && !slim_landscape)
    }

    /// Width of the result card summary.
    #[func]
    fn summary_width(x: f64) -> f64 {
        0.0f64.max((x - 40.0).min(315.0))
    }

    /// Enemy panel texts, intel line and break badge state from the state.
    #[func]
    fn enemy_hud(
        enemy_hp: i64,
        enemy_max: i64,
        weakness_text: GString,
        burn: i64,
        poison: i64,
        break_recovery: bool,
        break_gauge: i64,
        break_max: i64,
        message: GString,
        phase_is_menu: bool,
    ) -> Dictionary<Variant, Variant> {
        let hp_text = format!("HP {}/{}", enemy_hp.max(0), enemy_max);
        let mut intel = vec![format!("Lemah: {}", weakness_text)];
        if enemy_hp <= 0 {
            intel.push("Tumbang".to_string());
        }
        if burn > 0 {
            intel.push("Terbakar".to_string());
        }
        if poison > 0 {
            intel.push("Racun".to_string());
        }
        let break_text = if break_recovery {
            "BREAK!".to_string()
        } else {
            format!("BREAK {}/{}", break_gauge, break_max)
        };
        let break_color = if break_recovery {
            Color::from_rgba(1.3, 1.1, 0.7, 1.0)
        } else {
            Color::from_rgba(1.0, 1.0, 1.0, 1.0)
        };
        let mut out = Dictionary::new();
        out.insert("hp_text", &GString::from(hp_text.as_str()).to_variant());
        out.insert("gauge_max", &enemy_max.max(1).to_variant());
        out.insert("gauge_value", &enemy_hp.max(0).to_variant());
        out.insert(
            "intel_text",
            &GString::from(intel.join("  ·  ").as_str()).to_variant(),
        );
        out.insert("break_visible", &(enemy_hp > 0).to_variant());
        out.insert(
            "break_text",
            &GString::from(break_text.as_str()).to_variant(),
        );
        out.insert("break_color", &break_color.to_variant());
        out.insert("message_text", &message.to_variant());
        out.insert("message_visible", &(!phase_is_menu).to_variant());
        out
    }

    /// Result card model.
    #[func]
    fn result_model(
        won: bool,
        coins: i64,
        jp: i64,
        reward_empty: bool,
        in_world: bool,
        foe_name: GString,
    ) -> Dictionary<Variant, Variant> {
        let title = if won { "Kemenangan" } else { "Regu Tumbang" };
        let detail = if won {
            format!("{} dikalahkan.", foe_name)
        } else {
            "Seluruh regu tumbang.".to_string()
        };
        let mut lines: Vec<String> = Vec::new();
        if won && !reward_empty {
            lines.push(format!("Koin   +{}", coins));
            lines.push(format!("JP     +{}", jp));
        }
        let rewards_text = lines.join("\n");
        let continue_text = if won {
            "Lanjut"
        } else if in_world {
            "Kembali ke wilayah"
        } else {
            "Pulih & ulangi"
        };
        let mut out = Dictionary::new();
        out.insert("title", &GString::from(title).to_variant());
        out.insert("detail", &GString::from(detail.as_str()).to_variant());
        out.insert(
            "rewards_text",
            &GString::from(rewards_text.as_str()).to_variant(),
        );
        out.insert("rewards_visible", &(!lines.is_empty()).to_variant());
        out.insert(
            "continue_text",
            &GString::from(continue_text).to_variant(),
        );
        out
    }

    /// Rectangles for `_place_wide`. Input keys: size, margin, clearance,
    /// slim, command_width, skill_width, skill_height, status_min, party,
    /// foe, turn_order_top, turn_order_right, turn_order_min_y, enemy_min_y,
    /// picker_open, deck_min, timing_min.
    #[func]
    fn wide_layout(input: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let size = get_vec2(&input, "size");
        let sx = size.x as f64;
        let sy = size.y as f64;
        let margin = get_f64(&input, "margin");
        let clearance = get_f64(&input, "clearance");
        let slim = get_bool(&input, "slim");
        let command_width = get_f64(&input, "command_width");
        let skill_width = get_f64(&input, "skill_width");
        let skill_height = get_f64(&input, "skill_height");
        let status_min = get_vec2(&input, "status_min");
        let party = get_rect2(&input, "party");
        let foe = get_rect2(&input, "foe");
        let turn_order_top = get_f64(&input, "turn_order_top");
        let turn_order_right = get_f64(&input, "turn_order_right");
        let turn_order_min_y = get_f64(&input, "turn_order_min_y");
        let enemy_min_y = get_f64(&input, "enemy_min_y");
        let picker_open = get_bool(&input, "picker_open");
        let deck_min = get_vec2(&input, "deck_min");
        let timing_min = get_vec2(&input, "timing_min");

        let edge = sx - margin;
        let mut status_width = clampf(sx * 0.21, if slim { 136.0 } else { 192.0 }, 246.0);
        status_width = status_width.max(status_min.x as f64);
        let status_left = edge - status_width;
        let status_rect = Rect2::new(
            Vector2::new(status_left as f32, margin as f32),
            Vector2::new(status_width as f32, status_min.y),
        );

        let timeline_end = turn_order_top + turn_order_min_y;
        let foe_width = clampf(sx * 0.25, if slim { 155.0 } else { 218.0 }, 292.0);
        let foe_left = clampf(
            foe.center().x as f64 - foe_width * 0.5,
            margin,
            margin.max(status_left - 12.0 - foe_width),
        );
        let enemy_height = 48.0f64.max(enemy_min_y);
        let enemy_top = margin.max(foe.position.y as f64 - enemy_height - clearance);
        let timeline_rect = Rect2::new(
            Vector2::new(margin as f32, margin as f32),
            Vector2::new(
                (turn_order_right - margin) as f32,
                (timeline_end - margin) as f32,
            ),
        );
        let mut enemy_rect = Rect2::new(
            Vector2::new(foe_left as f32, enemy_top as f32),
            Vector2::new(foe_width as f32, enemy_height as f32),
        );
        if enemy_rect.intersects(timeline_rect) {
            enemy_rect.position.y = (timeline_end + 8.0) as f32;
        }

        let mut deck_left = clampf(party.position.x as f64 - clearance, margin, sx * 0.18);
        let mut deck_limit =
            (foe.position.x as f64 - clearance).min(sx * if slim { 0.49 } else { 0.54 });
        let bottom = party.position.y as f64 - clearance;
        let deck_room = (deck_min.y as f64).max(bottom - timeline_end - 12.0);
        let deck_height = clampf(
            if picker_open {
                skill_height
            } else {
                deck_min.y as f64
            },
            deck_min.y as f64,
            deck_room,
        );
        if enemy_rect.end().y as f64 > bottom - deck_height
            && (enemy_rect.position.y as f64) < bottom
        {
            deck_limit = deck_limit.min(enemy_rect.position.x as f64 - 12.0);
        }
        if deck_limit - deck_left < deck_min.x as f64 {
            deck_left = margin.max(deck_limit - deck_min.x as f64);
        }
        let deck_width =
            (if picker_open { skill_width } else { command_width }).min(deck_limit - deck_left);
        let console_rect = Rect2::new(
            Vector2::new(deck_left as f32, (bottom - deck_height) as f32),
            Vector2::new(deck_min.x.max(deck_width as f32), deck_height as f32),
        );

        let message_rect = Rect2::new(
            Vector2::new(margin as f32, (sy - 40.0) as f32),
            Vector2::new((sx * 0.35) as f32, 24.0),
        );
        let timing_height = (timing_min.y as f64).max(84.0);
        let timing_width = (timing_min.x as f64).max(400.0f64.min(deck_limit - deck_left));
        let mut timing_rect = Rect2::new(
            Vector2::new(deck_left as f32, (bottom - timing_height) as f32),
            Vector2::new(timing_width as f32, timing_height as f32),
        );
        // Match the accessibility-zoom lanes in the GDScript fallback.
        let console_rect = if slim && get_bool(&input, "tight") {
            let lane_width = 190.0f32.max(deck_min.x);
            enemy_rect = Rect2::new(
                Vector2::new(margin as f32 + lane_width + 8.0, margin as f32),
                Vector2::new((status_left - margin - lane_width as f64 - 16.0).max(0.0) as f32, enemy_height as f32),
            );
            timing_rect = Rect2::new(
                Vector2::new(margin as f32, margin.max(bottom - timing_height) as f32),
                Vector2::new(lane_width, timing_height as f32),
            );
            Rect2::new(
                Vector2::new(margin as f32, margin.max(bottom - deck_height) as f32),
                Vector2::new(lane_width, deck_height as f32),
            )
        } else {
            console_rect
        };

        let mut out = Dictionary::new();
        out.insert("status_rect", &status_rect.to_variant());
        out.insert("enemy_rect", &enemy_rect.to_variant());
        out.insert("console_rect", &console_rect.to_variant());
        out.insert("message_rect", &message_rect.to_variant());
        out.insert("timing_rect", &timing_rect.to_variant());
        out
    }

    /// Offsets for `_place_compact`. Input keys: status_min_y,
    /// turn_order_top, turn_order_min_y, enemy_min_y, commands_min_y.
    #[func]
    fn compact_layout(input: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let status_min_y = get_f64(&input, "status_min_y");
        let turn_order_top = get_f64(&input, "turn_order_top");
        let turn_order_min_y = get_f64(&input, "turn_order_min_y");
        let enemy_min_y = get_f64(&input, "enemy_min_y");
        let commands_min_y = get_f64(&input, "commands_min_y");

        let status_top = -(status_min_y + 8.0);
        let console_bottom = status_top - 8.0;
        let enemy_top = turn_order_top + turn_order_min_y + 4.0;
        let enemy_bottom = enemy_top + 48.0f64.max(enemy_min_y);
        let available = 96.0f64.max(console_bottom - 8.0 - (enemy_bottom + 28.0));
        let height = clampf(commands_min_y, 96.0, available);
        let console_top = console_bottom - height;
        let message_bottom = console_top - 4.0;
        let message_top = message_bottom - 24.0;

        let mut out = Dictionary::new();
        out.insert("status_top", &status_top.to_variant());
        out.insert("console_bottom", &console_bottom.to_variant());
        out.insert("console_top", &console_top.to_variant());
        out.insert("enemy_top", &enemy_top.to_variant());
        out.insert("enemy_bottom", &enemy_bottom.to_variant());
        out.insert("message_top", &message_top.to_variant());
        out.insert("message_bottom", &message_bottom.to_variant());
        out.insert("timing_top", &console_top.to_variant());
        out.insert("timing_bottom", &console_bottom.to_variant());
        out.insert("arena_slot_bottom", &(console_top - 4.0).to_variant());
        out
    }

    /// Anchor offsets for the turn order strip.
    #[func]
    fn turn_order_offsets(
        narrow: bool,
        margin: f64,
        x: f64,
    ) -> Dictionary<Variant, Variant> {
        let (left, right, top) = if narrow {
            (16.0, -16.0, 0.0)
        } else {
            (margin, 520.0f64.min(x * 0.62), margin)
        };
        let mut out = Dictionary::new();
        out.insert("left", &left.to_variant());
        out.insert("right", &right.to_variant());
        out.insert("top", &top.to_variant());
        out.insert("bottom", &top.to_variant());
        out
    }

    /// Position of the enemy reticle inside the arena slot.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn enemy_target_position(
        profile_present: bool,
        enemy_height: f64,
        feet: Vector2,
        window: Vector2,
        stacked_width: f64,
        slim: bool,
        foe_bounds: Rect2,
        target_size: Vector2,
        slot_size: Vector2,
    ) -> Vector2 {
        let head = if profile_present {
            -enemy_height * 0.98
        } else {
            0.0
        };
        let mut point = Vector2::new(feet.x, feet.y + head as f32);
        if (window.y as f64) < window.x as f64 && (window.x as f64 >= stacked_width || slim) {
            point = Vector2::new(
                foe_bounds.position.x - 16.0,
                foe_bounds.position.y + target_size.y,
            );
        }
        Vector2::new(
            clampf(
                point.x as f64 - target_size.x as f64 / 2.0,
                0.0,
                0.0f64.max(slot_size.x as f64 - target_size.x as f64),
            ) as f32,
            clampf(
                point.y as f64 - target_size.y as f64,
                0.0,
                0.0f64.max(slot_size.y as f64 - target_size.y as f64),
            ) as f32,
        )
    }

    #[func]
    fn ally_target_position(feet: Vector2, height: f64, target_size: Vector2) -> Vector2 {
        let point_y = feet.y as f64 - (height + 3.0);
        Vector2::new(
            0.0f64.max(feet.x as f64 - target_size.x as f64 / 2.0) as f32,
            0.0f64.max(point_y) as f32,
        )
    }

    /// Scale and position for `_apply_camera_pose`.
    #[func]
    fn camera_pose(
        pose: Vector3,
        slot_size: Vector2,
        pivot: Vector2,
    ) -> Dictionary<Variant, Variant> {
        let overscan = 0.0f64.max(pose.z as f64 - 1.0);
        let backward_x = (slot_size.x as f64 - pivot.x as f64) * overscan;
        let backward_y = (slot_size.y as f64 - pivot.y as f64) * overscan;
        let forward_x = pivot.x as f64 * overscan;
        let forward_y = pivot.y as f64 * overscan;
        let mut out = Dictionary::new();
        out.insert("scale", &(Vector2::new(1.0, 1.0) * pose.z).to_variant());
        out.insert(
            "position",
            &Vector2::new(
                clampf(pose.x as f64, -backward_x, forward_x) as f32,
                clampf(pose.y as f64, -backward_y, forward_y) as f32,
            )
            .to_variant(),
        );
        out
    }

    /// Punch and settle poses for `_camera_impact`.
    #[func]
    fn camera_impact_poses(
        initial: Vector3,
        offset: Vector2,
        zoom: f64,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(
            "punch",
            &Vector3::new(initial.x + 3.0, initial.y - 1.0, initial.z.max(1.035)).to_variant(),
        );
        out.insert("settle", &Vector3::new(offset.x, offset.y, zoom as f32).to_variant());
        out
    }

    /// Camera target for the phase transition in `_cinematic_step`.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn cinematic_camera(
        phase: i64,
        last_phase: i64,
        menu: i64,
        prep: i64,
        windup: i64,
        won: i64,
        lost: i64,
    ) -> Dictionary<Variant, Variant> {
        let changed = phase != last_phase;
        let mut call = false;
        let mut offset = Vector2::new(0.0, 0.0);
        let mut zoom = 1.0;
        let mut duration = 0.0;
        if changed {
            if phase == menu {
                call = true;
                duration = 0.3;
            } else if phase == prep {
                call = true;
                offset = Vector2::new(6.0, 0.0);
                zoom = 1.025;
                duration = 0.22;
            } else if phase == windup {
                call = true;
                offset = Vector2::new(8.0, 0.0);
                zoom = 1.03;
                duration = 0.25;
            } else if phase == won || phase == lost {
                call = true;
                duration = 0.45;
            }
        }
        let mut out = Dictionary::new();
        out.insert("changed", &changed.to_variant());
        out.insert("call", &call.to_variant());
        out.insert("offset", &offset.to_variant());
        out.insert("zoom", &zoom.to_variant());
        out.insert("duration", &duration.to_variant());
        out
    }

    /// Target emphasis for the selected skill preview. `kind` is `attack`,
    /// `heal`, `guard` or empty.
    #[func]
    fn preview_targets(
        active: bool,
        cost: i64,
        kind: GString,
        ap: i64,
        enemy_hp: i64,
        injured: i64,
        active_ally: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut enemy_selected = false;
        let mut projected = -1i64;
        if active && cost <= ap {
            match kind.to_string().as_str() {
                "attack" => enemy_selected = enemy_hp > 0,
                "heal" => projected = injured,
                "guard" => projected = active_ally,
                _ => {}
            }
        }
        let (offset, zoom) = if enemy_selected {
            (Vector2::new(8.0, 0.0), 1.02)
        } else if projected >= 0 {
            (Vector2::new(-8.0, 0.0), 1.02)
        } else {
            (Vector2::new(0.0, 0.0), 1.0)
        };
        let mut out = Dictionary::new();
        out.insert("enemy_selected", &enemy_selected.to_variant());
        out.insert("projected_ally", &projected.to_variant());
        out.insert("camera_offset", &offset.to_variant());
        out.insert("camera_zoom", &zoom.to_variant());
        out.insert("camera_duration", &0.2f64.to_variant());
        out
    }
}
