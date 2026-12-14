use godot::prelude::*;

/// Read-model for the turn timeline of BattleTurnOrderV2.
///
/// The node owns the timeline panels and their portraits; this helper decides
/// which actors are shown, which entry is current, whether the cached display
/// changed, and the per-chip text/colour/tooltip. `_seen_timeline` and
/// `_seen_order` stay on the GDScript node and are handed in/out so the
/// fallback path keeps working unchanged.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleTurnOrderV2 {
    base: Base<RefCounted>,
}

fn to_i64(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    0
}

fn to_bool(value: &Variant) -> bool {
    value.try_to::<bool>().unwrap_or(false)
}

fn timeline_equal(
    seen: &Array<Variant>,
    turn: i64,
    mask: i64,
    compact: bool,
    finished: bool,
    intro: bool,
) -> bool {
    if seen.len() != 5 {
        return false;
    }
    let value = |index: usize| seen.get(index).unwrap_or_default();
    to_i64(&value(0)) == turn
        && to_i64(&value(1)) == mask
        && value(2).try_to::<bool>().ok() == Some(compact)
        && value(3).try_to::<bool>().ok() == Some(finished)
        && value(4).try_to::<bool>().ok() == Some(intro)
}

fn order_equal(order: &Array<Variant>, seen: &Array<Variant>) -> bool {
    if order.len() != seen.len() {
        return false;
    }
    for index in 0..order.len() {
        let current = order.get(index).map(|value| to_i64(&value)).unwrap_or(-1);
        let previous = seen.get(index).map(|value| to_i64(&value)).unwrap_or(-2);
        if current != previous {
            return false;
        }
    }
    true
}

#[godot_api]
impl VvBattleTurnOrderV2 {
    /// `"AP %d  ·  BP %d  ·  BOOST ×%d"`.
    #[func]
    fn resources_text(ap: i64, bp: i64, boost: i64) -> GString {
        GString::from(format!("AP {}  ·  BP {}  ·  BOOST ×{}", ap, bp, boost).as_str())
    }

    /// Timeline entries to show after the current turn, or `changed = false`
    /// when the cached display is still valid.
    #[func]
    fn timeline_plan(
        turn: i64,
        order: Array<Variant>,
        downed: Array<Variant>,
        finished: bool,
        intro: bool,
        enemy: i64,
        compact: bool,
        child_count: i64,
        seen_timeline: Array<Variant>,
        seen_order: Array<Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut mask = 0i64;
        for (index, value) in downed.iter_shared().enumerate() {
            if to_bool(&value) {
                mask |= 1i64 << index;
            }
        }
        let changed =
            !(timeline_equal(&seen_timeline, turn, mask, compact, finished, intro)
                && order_equal(&order, &seen_order));

        let mut entries: Array<Variant> = Array::new();
        if !finished {
            let order_len = order.len() as i64;
            let mut timeline_index = 0i64;
            let mut turn_index = turn;
            while turn_index < order_len {
                let actor = order
                    .get(turn_index as usize)
                    .map(|value| to_i64(&value))
                    .unwrap_or(enemy);
                let is_downed = if actor >= 0 {
                    downed.get(actor as usize).map(|value| to_bool(&value)).unwrap_or(false)
                } else {
                    false
                };
                if actor != enemy && is_downed {
                    turn_index += 1;
                    continue;
                }
                if timeline_index >= child_count {
                    break;
                }
                let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
                entry.insert("actor", &actor.to_variant());
                entry.insert(
                    "is_current",
                    &(turn_index == turn && !intro).to_variant(),
                );
                entries.push(&entry.to_variant());
                timeline_index += 1;
                turn_index += 1;
            }
        }

        let mut display: Array<Variant> = Array::new();
        display.push(&turn.to_variant());
        display.push(&mask.to_variant());
        display.push(&compact.to_variant());
        display.push(&finished.to_variant());
        display.push(&intro.to_variant());

        let mut out = Dictionary::new();
        out.insert("changed", &changed.to_variant());
        out.insert("entries", &entries.to_variant());
        out.insert("visible", &(!entries.is_empty()).to_variant());
        out.insert("seen_timeline", &display.to_variant());
        out.insert("seen_order", &order.to_variant());
        out
    }

    /// Text, colour and frame decisions for one timeline chip.
    #[func]
    fn turn_model(
        full_name: GString,
        foe: bool,
        is_current: bool,
        label_has_color: bool,
    ) -> Dictionary<Variant, Variant> {
        let name = full_name.to_string();
        let label_text = if foe {
            name.split(' ').next().unwrap_or("").to_string()
        } else {
            name.clone()
        };
        let tooltip = format!(
            "{} · {}",
            name,
            if is_current {
                "Giliran saat ini"
            } else if foe {
                "Lawan"
            } else {
                "Regu"
            }
        );
        let mut out = Dictionary::new();
        out.insert("marker_visible", &is_current.to_variant());
        out.insert("label_text", &GString::from(label_text.as_str()).to_variant());
        out.insert("tooltip", &GString::from(tooltip.as_str()).to_variant());
        out.insert(
            "frame",
            &GString::from(if is_current { "current" } else { "turn" }).to_variant(),
        );
        out.insert("add_foe_color", &(foe && !label_has_color).to_variant());
        out.insert("clear_color", &(!foe && label_has_color).to_variant());
        out
    }
}
