use godot::prelude::*;

/// Display model for the scalar comparison card of BattleVectorV2.
///
/// The GDScript node keeps every control (`Label`, `ProgressBar`, `show`/
/// `hide`); this helper decides what the card should display for a snapshot:
/// which mode it is in, the captions and the normalized bar values. Keeping
/// the decision here lets the node stay a thin painter.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvBattleVectorV2 {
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

fn to_text(value: &Variant) -> String {
    value
        .try_to::<GString>()
        .map(|text| text.to_string())
        .unwrap_or_default()
}

fn text(copy: &Dictionary<Variant, Variant>, key: &str) -> String {
    copy.get(key).map(|value| to_text(&value)).unwrap_or_default()
}

/// GDScript `template % value` for a single `%s` placeholder.
fn format_percent_s(template: &str, value: &str) -> String {
    let mut out = String::new();
    let mut chars = template.chars().peekable();
    let mut used = false;
    while let Some(ch) = chars.next() {
        if ch != '%' {
            out.push(ch);
            continue;
        }
        match chars.peek() {
            Some('%') => {
                chars.next();
                out.push('%');
            }
            Some('s') if !used => {
                chars.next();
                out.push_str(value);
                used = true;
            }
            _ => out.push('%'),
        }
    }
    out
}

fn hidden_plan() -> Dictionary<Variant, Variant> {
    let mut plan = Dictionary::new();
    plan.insert("visible", &false.to_variant());
    plan
}

fn comparison_plan(
    title: &str,
    explanation: &str,
    before_caption: &str,
    before: i64,
    after_caption: &str,
    after: i64,
    cap: i64,
) -> Dictionary<Variant, Variant> {
    let scale_max = 1i64.max(cap.max(before.max(after)));
    let before_text = if cap > 0 {
        format!("{}/{}", before, cap)
    } else {
        before.to_string()
    };
    let after_text = if cap > 0 {
        format!("{}/{}", after, cap)
    } else {
        after.to_string()
    };
    let mut comparison: Dictionary<Variant, Variant> = Dictionary::new();
    comparison.insert("before_caption", &GString::from(before_caption).to_variant());
    comparison.insert("before", &before.to_variant());
    comparison.insert("after_caption", &GString::from(after_caption).to_variant());
    comparison.insert("after", &after.to_variant());
    comparison.insert("scale_max", &scale_max.to_variant());
    comparison.insert(
        "before_text",
        &GString::from(before_text.as_str()).to_variant(),
    );
    comparison.insert("after_text", &GString::from(after_text.as_str()).to_variant());

    let mut plan = Dictionary::new();
    plan.insert("visible", &true.to_variant());
    plan.insert("title", &GString::from(title).to_variant());
    plan.insert("explanation", &GString::from(explanation).to_variant());
    plan.insert("comparison_visible", &true.to_variant());
    plan.insert("comparison", &comparison.to_variant());
    plan
}

fn heal_plan(
    preview: &Dictionary<Variant, Variant>,
    allies: &Array<Variant>,
    copy: &Dictionary<Variant, Variant>,
) -> Dictionary<Variant, Variant> {
    let target = preview
        .get("target")
        .map(|value| to_i64(&value))
        .unwrap_or(-1);
    if target < 0 || target as usize >= allies.len() {
        let mut plan = Dictionary::new();
        plan.insert("visible", &true.to_variant());
        plan.insert(
            "title",
            &GString::from(format_percent_s(&text(copy, "healing_title"), "HP").as_str())
                .to_variant(),
        );
        plan.insert(
            "explanation",
            &GString::from(text(copy, "no_healing_recipient").as_str()).to_variant(),
        );
        plan.insert("comparison_visible", &false.to_variant());
        return plan;
    }
    let ally = allies
        .get(target as usize)
        .and_then(|value| value.try_to::<Dictionary<Variant, Variant>>().ok())
        .unwrap_or_default();
    let name = ally
        .get("name")
        .map(|value| to_text(&value))
        .unwrap_or_default();
    let hp = ally.get("hp").map(|value| to_i64(&value)).unwrap_or(0);
    let max_hp = ally.get("max_hp").map(|value| to_i64(&value)).unwrap_or(0);
    let amount = preview
        .get("amount")
        .map(|value| to_i64(&value))
        .unwrap_or(0);
    comparison_plan(
        &format_percent_s(&text(copy, "healing_title"), &name),
        &text(copy, "healing_explanation"),
        "HP kini",
        hp,
        "HP pulih",
        hp + amount,
        max_hp,
    )
}

#[godot_api]
impl VvBattleVectorV2 {
    /// What `render(snapshot, allies)` should paint. `copy` carries the
    /// `@export` strings so they stay owned by the GDScript node.
    #[func]
    fn render_plan(
        phase: GString,
        selected: i64,
        ap: i64,
        preview: Dictionary<Variant, Variant>,
        skill_costs: Array<Variant>,
        allies: Array<Variant>,
        copy: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        if phase.to_string() != "menu" {
            return hidden_plan();
        }
        if selected < 0 || selected as usize >= skill_costs.len() {
            return hidden_plan();
        }
        let cost = skill_costs
            .get(selected as usize)
            .map(|value| to_i64(&value))
            .unwrap_or(0);
        if cost > ap {
            return hidden_plan();
        }
        let kind = preview
            .get("kind")
            .map(|value| to_text(&value))
            .unwrap_or_default();
        match kind.as_str() {
            "damage" => comparison_plan(
                &text(&copy, "damage_title"),
                &text(&copy, "damage_explanation"),
                "Normal",
                preview
                    .get("normal")
                    .map(|value| to_i64(&value))
                    .unwrap_or(0),
                "Tepat",
                preview
                    .get("precise")
                    .map(|value| to_i64(&value))
                    .unwrap_or(0),
                0,
            ),
            "heal" => heal_plan(&preview, &allies, &copy),
            "guard" => comparison_plan(
                &text(&copy, "guard_title"),
                &text(&copy, "guard_explanation"),
                "Normal",
                preview
                    .get("normal")
                    .map(|value| to_i64(&value))
                    .unwrap_or(0),
                "Tangkis",
                preview
                    .get("guarded")
                    .map(|value| to_i64(&value))
                    .unwrap_or(0),
                0,
            ),
            _ => hidden_plan(),
        }
    }
}
