use godot::prelude::*;

/// Pure catalog/session logic behind VfData.
///
/// VfData itself stays a GDScript RefCounted: it owns the loaded documents,
/// the mutable session snapshot and the `changed` signal. This helper holds
/// the rules that only read or derive values (catalog lookups, party stats,
/// tonic/equipment/job math, journal and map projections); mutating entry
/// points return a plan that the shim applies before emitting `changed`.
///
/// Constants (NO_JOB, JP_PER_LEVEL, MASTERY_THRESHOLD) stay in the GDScript
/// file and are passed in as arguments.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvVfData {
    base: Base<RefCounted>,
}

// --- Variant helpers ----------------------------------------------------

fn dict_of(value: Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn array_of(value: Variant) -> Array<Variant> {
    value.try_to::<Array<Variant>>().unwrap_or_default()
}

fn get_or(dict: &Dictionary<Variant, Variant>, key: &str, default: Variant) -> Variant {
    dict.get(key).unwrap_or(default)
}

fn dict_field(dict: &Dictionary<Variant, Variant>, key: &str) -> Dictionary<Variant, Variant> {
    dict_of(get_or(
        dict,
        key,
        Dictionary::<Variant, Variant>::new().to_variant(),
    ))
}

fn array_field(dict: &Dictionary<Variant, Variant>, key: &str) -> Array<Variant> {
    array_of(get_or(dict, key, Array::<Variant>::new().to_variant()))
}

/// Mirror of GDScript `int(value)` for the shapes legacy JSON produces.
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
        return parse_prefix_int(text.to_string().as_str());
    }
    0
}

fn parse_prefix_int(text: &str) -> i64 {
    let trimmed = text.trim();
    let mut chars = trimmed.chars().peekable();
    let mut sign = 1_i64;
    if let Some(&first) = chars.peek() {
        if first == '+' || first == '-' {
            if first == '-' {
                sign = -1;
            }
            chars.next();
        }
    }
    let mut digits = String::new();
    while let Some(&c) = chars.peek() {
        if c.is_ascii_digit() {
            digits.push(c);
            chars.next();
        } else {
            break;
        }
    }
    if digits.is_empty() {
        return 0;
    }
    sign * digits.parse::<i64>().unwrap_or(0)
}

/// Mirror of GDScript `str(value)` for the shapes used by the UI.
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
        return if flag { "true" } else { "false" }.to_string();
    }
    String::new()
}

fn text_field(dict: &Dictionary<Variant, Variant>, key: &str, default: &str) -> String {
    match dict.get(key) {
        Some(value) => to_text(&value),
        None => default.to_string(),
    }
}

fn int_field(dict: &Dictionary<Variant, Variant>, key: &str, default: i64) -> i64 {
    match dict.get(key) {
        Some(value) => to_int(&value),
        None => default,
    }
}

// --- Catalog helpers ----------------------------------------------------

fn ally(allies: &Array<Variant>, index: i64) -> Dictionary<Variant, Variant> {
    if allies.is_empty() {
        return Dictionary::new();
    }
    let clamped = index.clamp(0, allies.len() as i64 - 1);
    allies
        .get(clamped as usize)
        .map(dict_of)
        .unwrap_or_default()
}

fn ally_max_hp(allies: &Array<Variant>, index: i64) -> i64 {
    let stats = dict_field(&ally(allies, index), "base_stats");
    int_field(&stats, "max_hp", 1)
}

fn ally_base_atk(allies: &Array<Variant>, index: i64) -> i64 {
    let stats = dict_field(&ally(allies, index), "base_stats");
    int_field(&stats, "atk", 0)
}

fn ally_base_def(allies: &Array<Variant>, index: i64) -> i64 {
    let stats = dict_field(&ally(allies, index), "base_stats");
    int_field(&stats, "def", 0)
}

fn equipment_atk(equipment: &Array<Variant>, index: i64) -> i64 {
    if index < 0 || index >= equipment.len() as i64 {
        return 0;
    }
    equipment
        .get(index as usize)
        .map(dict_of)
        .map(|entry| int_field(&entry, "atk_bonus", 0))
        .unwrap_or(0)
}

fn equipment_def(equipment: &Array<Variant>, index: i64) -> i64 {
    if index < 0 || index >= equipment.len() as i64 {
        return 0;
    }
    equipment
        .get(index as usize)
        .map(dict_of)
        .map(|entry| int_field(&entry, "def_bonus", 0))
        .unwrap_or(0)
}

fn equipment_name(equipment: &Array<Variant>, index: i64) -> String {
    if index >= 0 && index < equipment.len() as i64 {
        let entry = equipment.get(index as usize).map(dict_of).unwrap_or_default();
        return text_field(&entry, "name", &format!("Perlengkapan {}", index));
    }
    "Tanpa perlengkapan".to_string()
}

fn skill_by_id(skills: &Array<Variant>, stable_id: &str) -> Dictionary<Variant, Variant> {
    for skill in skills.iter_shared() {
        let entry = dict_of(skill);
        if text_field(&entry, "stable_id", "") == stable_id {
            return entry;
        }
    }
    Dictionary::new()
}

fn effective_stats(
    allies: &Array<Variant>,
    equipment: &Array<Variant>,
    equipped: &Array<Variant>,
    index: i64,
) -> Dictionary<Variant, Variant> {
    let item = if index >= 0 && index < equipped.len() as i64 {
        to_int(&equipped.get(index as usize).unwrap_or_default())
    } else {
        0
    };
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert(
        "atk",
        &(ally_base_atk(allies, index) + equipment_atk(equipment, item)).to_variant(),
    );
    out.insert(
        "def",
        &(ally_base_def(allies, index) + equipment_def(equipment, item)).to_variant(),
    );
    out
}

fn most_injured(hp: &Array<Variant>, allies: &Array<Variant>) -> i64 {
    let mut best: i64 = -1;
    let count = (hp.len() as i64).min(allies.len() as i64);
    for i in 0..count {
        let current = to_int(&hp.get(i as usize).unwrap_or_default());
        let max_hp = ally_max_hp(allies, i);
        if current <= 0 || current >= max_hp {
            continue;
        }
        if best < 0 {
            best = i;
            continue;
        }
        let best_hp = to_int(&hp.get(best as usize).unwrap_or_default());
        if current * ally_max_hp(allies, best) < best_hp * max_hp {
            best = i;
        }
    }
    best
}

fn tonic(consumables: &Array<Variant>) -> Dictionary<Variant, Variant> {
    if consumables.is_empty() {
        return Dictionary::new();
    }
    consumables.get(0).map(dict_of).unwrap_or_default()
}

fn tonic_heal(consumables: &Array<Variant>) -> i64 {
    int_field(&tonic(consumables), "heal_amount", 20)
}

fn tonic_price(consumables: &Array<Variant>) -> i64 {
    int_field(&tonic(consumables), "shop_price", 5)
}

fn tonic_max(consumables: &Array<Variant>) -> i64 {
    int_field(&tonic(consumables), "max_hold", 9)
}

fn skill_reason_text(skill: &Dictionary<Variant, Variant>) -> String {
    let learned = skill
        .get("learned")
        .and_then(|value| value.try_to::<bool>().ok())
        .unwrap_or(false);
    if learned {
        return "Sudah dipelajari.".to_string();
    }
    let reason = text_field(skill, "reason", "");
    let cost = int_field(skill, "cost", 0);
    if reason == "requires" {
        let requires = text_field(skill, "requires", "");
        return if requires != "" {
            format!("Terkunci: butuh {}.", requires)
        } else {
            "Terkunci: prasyarat belum dipelajari.".to_string()
        };
    }
    if reason == "jp" {
        return format!("JP kurang: butuh {} JP.", cost);
    }
    if reason == "ok" {
        return format!("Siap dipelajari · {} JP.", cost);
    }
    format!("Terkunci · {} JP.", cost)
}

fn jp_state(
    jp: &Array<Variant>,
    learned: &Array<Variant>,
    jobs: &Array<Variant>,
    ally_index: i64,
    job: i64,
    jp_per_level: i64,
    mastery_threshold: i64,
) -> Dictionary<Variant, Variant> {
    let mut total = 0;
    if ally_index >= 0 && ally_index < jp.len() as i64 {
        let row = array_of(jp.get(ally_index as usize).unwrap_or_default());
        if job >= 0 && job < row.len() as i64 {
            total = to_int(&row.get(job as usize).unwrap_or_default());
        }
    }
    let mut mask = 0;
    if ally_index >= 0 && ally_index < learned.len() as i64 {
        let row = array_of(learned.get(ally_index as usize).unwrap_or_default());
        if job >= 0 && job < row.len() as i64 {
            mask = to_int(&row.get(job as usize).unwrap_or_default());
        }
    }
    let mut spent = 0;
    if job >= 0 && job < jobs.len() as i64 {
        let job_row = jobs.get(job as usize).map(dict_of).unwrap_or_default();
        for entry in array_field(&job_row, "tree").iter_shared() {
            let entry = dict_of(entry);
            let index = int_field(&entry, "index", 0);
            if mask & (1_i64 << index) != 0 {
                spent += int_field(&entry, "jp_cost", 0);
            }
        }
    }
    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("jp", &total.to_variant());
    out.insert("spent", &spent.to_variant());
    out.insert("available", &(0_i64.max(total - spent)).to_variant());
    out.insert(
        "level",
        &(1 + total / jp_per_level.max(1)).to_variant(),
    );
    out.insert("mastery", &(total >= mastery_threshold).to_variant());
    out.insert("max", &mastery_threshold.to_variant());
    out
}

fn skill_state(
    jobs: &Array<Variant>,
    skills: &Array<Variant>,
    jp: &Array<Variant>,
    learned: &Array<Variant>,
    ally_index: i64,
    job: i64,
    tree_index: i64,
    jp_per_level: i64,
    mastery_threshold: i64,
) -> Dictionary<Variant, Variant> {
    let tree = if job >= 0 && job < jobs.len() as i64 {
        array_field(&jobs.get(job as usize).map(dict_of).unwrap_or_default(), "tree")
    } else {
        Array::<Variant>::new()
    };
    if tree_index < 0 || tree_index >= tree.len() as i64 {
        return Dictionary::new();
    }
    let entry = tree.get(tree_index as usize).map(dict_of).unwrap_or_default();
    let cost = int_field(&entry, "jp_cost", 0);
    let requires = entry.get("requires").unwrap_or(Variant::nil());
    let mut mask = 0;
    if ally_index >= 0 && ally_index < learned.len() as i64 {
        let row = array_of(learned.get(ally_index as usize).unwrap_or_default());
        if job >= 0 && job < row.len() as i64 {
            mask = to_int(&row.get(job as usize).unwrap_or_default());
        }
    }
    let state = jp_state(jp, learned, jobs, ally_index, job, jp_per_level, mastery_threshold);
    let is_learned = mask & (1_i64 << tree_index) != 0;
    let prereq_ok = requires.is_nil() || (mask & (1_i64 << to_int(&requires)) != 0);
    let mut reason = "ok";
    if is_learned {
        reason = "learned";
    } else if !prereq_ok {
        reason = "requires";
    } else if to_int(&state.get("available").unwrap_or_default()) < cost {
        reason = "jp";
    }
    let stable_id = text_field(&entry, "skill_id", "");
    let skill = skill_by_id(skills, stable_id.as_str());
    let mut requires_name = String::new();
    if !requires.is_nil() && to_int(&requires) < tree.len() as i64 {
        let req_entry = tree
            .get(to_int(&requires) as usize)
            .map(dict_of)
            .unwrap_or_default();
        let req_skill = skill_by_id(skills, text_field(&req_entry, "skill_id", "").as_str());
        requires_name = text_field(&req_skill, "name", "");
    }
    let mut reason_doc = Dictionary::<Variant, Variant>::new();
    reason_doc.insert("learned", &is_learned.to_variant());
    reason_doc.insert("reason", &GString::from(reason).to_variant());
    reason_doc.insert("cost", &cost.to_variant());
    reason_doc.insert(
        "requires",
        &GString::from(requires_name.as_str()).to_variant(),
    );

    let mut out = Dictionary::<Variant, Variant>::new();
    out.insert("tree_index", &tree_index.to_variant());
    out.insert("cost", &cost.to_variant());
    out.insert("requires", &requires);
    out.insert(
        "requires_name",
        &GString::from(requires_name.as_str()).to_variant(),
    );
    out.insert("learned", &is_learned.to_variant());
    out.insert("available", &(reason == "ok").to_variant());
    out.insert("reason", &GString::from(reason).to_variant());
    out.insert(
        "reason_text",
        &GString::from(skill_reason_text(&reason_doc).as_str()).to_variant(),
    );
    out.insert("skill", &skill.to_variant());
    out.insert(
        "name",
        &GString::from(
            match skill.get("name") {
                Some(value) => to_text(&value),
                None => text_field(&entry, "skill_id", "Skill"),
            }
            .as_str(),
        )
        .to_variant(),
    );
    out.insert(
        "kind",
        &GString::from(text_field(&skill, "kind", "").as_str()).to_variant(),
    );
    out.insert("power", &int_field(&skill, "power", 0).to_variant());
    out.insert("ap_cost", &int_field(&skill, "ap_cost", 0).to_variant());
    out
}

#[godot_api]
impl VvVfData {
    // --- Catalog helpers ---------------------------------------------

    #[func]
    fn ally_count(allies: Array<Variant>) -> i64 {
        allies.len() as i64
    }

    #[func]
    fn ally(allies: Array<Variant>, index: i64) -> Dictionary<Variant, Variant> {
        ally(&allies, index)
    }

    #[func]
    fn ally_name(allies: Array<Variant>, index: i64) -> GString {
        let entry = ally(&allies, index);
        GString::from(text_field(&entry, "name", "Anggota").as_str())
    }

    #[func]
    fn ally_role(allies: Array<Variant>, index: i64) -> GString {
        let entry = ally(&allies, index);
        GString::from(text_field(&entry, "role", "").as_str())
    }

    #[func]
    fn ally_max_hp(allies: Array<Variant>, index: i64) -> i64 {
        ally_max_hp(&allies, index)
    }

    #[func]
    fn ally_base_atk(allies: Array<Variant>, index: i64) -> i64 {
        ally_base_atk(&allies, index)
    }

    #[func]
    fn ally_base_def(allies: Array<Variant>, index: i64) -> i64 {
        ally_base_def(&allies, index)
    }

    #[func]
    fn ally_primary_job(allies: Array<Variant>, index: i64) -> i64 {
        int_field(&ally(&allies, index), "primary_job", 0)
    }

    #[func]
    fn job_name(jobs: Array<Variant>, job: i64, no_job: i64) -> GString {
        if job == no_job || job < 0 || job >= jobs.len() as i64 {
            return "Tidak ada".into();
        }
        let entry = jobs.get(job as usize).map(dict_of).unwrap_or_default();
        GString::from(text_field(&entry, "name", format!("Job {}", job).as_str()).as_str())
    }

    #[func]
    fn job_color(jobs: Array<Variant>, job: i64, no_job: i64, muted: Color) -> Color {
        if job == no_job || job < 0 || job >= jobs.len() as i64 {
            return muted;
        }
        let entry = jobs.get(job as usize).map(dict_of).unwrap_or_default();
        let rgb = array_field(&entry, "color");
        let fallback = [55_i64, 205, 188];
        let mut channels = [0_i64; 3];
        for i in 0..3 {
            channels[i] = match rgb.get(i) {
                Some(value) => to_int(&value),
                None => fallback[i],
            };
        }
        Color::from_rgba(
            channels[0].clamp(0, 255) as f32 / 255.0,
            channels[1].clamp(0, 255) as f32 / 255.0,
            channels[2].clamp(0, 255) as f32 / 255.0,
            1.0,
        )
    }

    #[func]
    fn equipment_name(equipment: Array<Variant>, index: i64) -> GString {
        GString::from(equipment_name(&equipment, index).as_str())
    }

    #[func]
    fn equipment_atk(equipment: Array<Variant>, index: i64) -> i64 {
        equipment_atk(&equipment, index)
    }

    #[func]
    fn equipment_def(equipment: Array<Variant>, index: i64) -> i64 {
        equipment_def(&equipment, index)
    }

    #[func]
    fn talisman_name(talismans: Array<Variant>, index: i64) -> GString {
        if index >= 0 && index < talismans.len() as i64 {
            let entry = talismans.get(index as usize).map(dict_of).unwrap_or_default();
            return GString::from(
                text_field(&entry, "name", format!("Talisman {}", index).as_str()).as_str(),
            );
        }
        "-".into()
    }

    #[func]
    fn talisman_effect(talismans: Array<Variant>, index: i64) -> GString {
        if index >= 0 && index < talismans.len() as i64 {
            let entry = talismans.get(index as usize).map(dict_of).unwrap_or_default();
            return GString::from(text_field(&entry, "effect", "").as_str());
        }
        "".into()
    }

    #[func]
    fn skill_by_id(skills: Array<Variant>, stable_id: GString) -> Dictionary<Variant, Variant> {
        skill_by_id(&skills, stable_id.to_string().as_str())
    }

    // --- Party stats -------------------------------------------------

    #[func]
    fn effective_stats(
        allies: Array<Variant>,
        equipment: Array<Variant>,
        equipped: Array<Variant>,
        index: i64,
    ) -> Dictionary<Variant, Variant> {
        effective_stats(&allies, &equipment, &equipped, index)
    }

    #[func]
    fn most_injured(hp: Array<Variant>, allies: Array<Variant>) -> i64 {
        most_injured(&hp, &allies)
    }

    // --- Inventory ---------------------------------------------------

    #[func]
    fn tonic(consumables: Array<Variant>) -> Dictionary<Variant, Variant> {
        tonic(&consumables)
    }

    #[func]
    fn tonic_heal(consumables: Array<Variant>) -> i64 {
        tonic_heal(&consumables)
    }

    #[func]
    fn tonic_price(consumables: Array<Variant>) -> i64 {
        tonic_price(&consumables)
    }

    #[func]
    fn tonic_max(consumables: Array<Variant>) -> i64 {
        tonic_max(&consumables)
    }

    #[func]
    fn tonic_preview(
        hp: Array<Variant>,
        allies: Array<Variant>,
        consumables: Array<Variant>,
        tonics: i64,
        coins: i64,
    ) -> Dictionary<Variant, Variant> {
        let target = most_injured(&hp, &allies);
        let max_tonics = tonic_max(&consumables);
        let clamped = tonics.min(max_tonics);
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("target", &target.to_variant());
        out.insert(
            "target_name",
            &(if target >= 0 {
                let entry = ally(&allies, target);
                GString::from(text_field(&entry, "name", "Anggota").as_str())
            } else {
                GString::new()
            })
            .to_variant(),
        );
        let before = if target >= 0 {
            to_int(&hp.get(target as usize).unwrap_or_default())
        } else {
            0
        };
        let max_hp = if target >= 0 {
            ally_max_hp(&allies, target)
        } else {
            0
        };
        out.insert("before", &before.to_variant());
        out.insert("max", &max_hp.to_variant());
        let mut after = 0;
        let mut heal = 0;
        let mut use_reason = String::new();
        if target >= 0 {
            after = max_hp.min(before + tonic_heal(&consumables));
            heal = after - before;
            if tonics <= 0 {
                use_reason = "Tonik habis.".to_string();
            }
        }
        out.insert("after", &after.to_variant());
        out.insert("heal", &heal.to_variant());
        out.insert("use_reason", &GString::from(use_reason.as_str()).to_variant());
        let mut buy_reason = String::new();
        if coins < tonic_price(&consumables) {
            buy_reason = format!(
                "Koin kurang: butuh {}, punya {}.",
                tonic_price(&consumables),
                coins
            );
        } else if clamped >= max_tonics {
            buy_reason = format!("Persediaan tonik penuh ({}).", max_tonics);
        }
        out.insert("buy_reason", &GString::from(buy_reason.as_str()).to_variant());
        out.insert(
            "rule",
            &GString::from(text_field(&tonic(&consumables), "target_rule", "").as_str())
                .to_variant(),
        );
        out.insert("tonics", &clamped.to_variant());
        out
    }

    #[func]
    fn use_tonic(
        hp: Array<Variant>,
        allies: Array<Variant>,
        consumables: Array<Variant>,
        tonics: i64,
    ) -> Dictionary<Variant, Variant> {
        let target = most_injured(&hp, &allies);
        let mut out = Dictionary::<Variant, Variant>::new();
        if tonics <= 0 || target < 0 {
            out.insert("ok", &false.to_variant());
            out.insert(
                "reason",
                &GString::from("Tidak ada penerima tonik.").to_variant(),
            );
            return out;
        }
        let before = to_int(&hp.get(target as usize).unwrap_or_default());
        let after = ally_max_hp(&allies, target).min(before + tonic_heal(&consumables));
        out.insert("ok", &true.to_variant());
        out.insert("target", &target.to_variant());
        out.insert("heal", &(after - before).to_variant());
        out.insert("after", &after.to_variant());
        out.insert("tonics", &(tonics - 1).to_variant());
        out
    }

    #[func]
    fn buy_tonic(consumables: Array<Variant>, tonics: i64, coins: i64) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        if tonics >= tonic_max(&consumables) {
            out.insert("ok", &false.to_variant());
            out.insert("reason", &GString::from("Persediaan penuh.").to_variant());
            return out;
        }
        if coins < tonic_price(&consumables) {
            out.insert("ok", &false.to_variant());
            out.insert("reason", &GString::from("Koin kurang.").to_variant());
            return out;
        }
        out.insert("ok", &true.to_variant());
        out.insert("tonics", &(tonics + 1).to_variant());
        out.insert("coins", &(coins - tonic_price(&consumables)).to_variant());
        out
    }

    // --- Equipment ---------------------------------------------------

    #[func]
    fn equipment_preview(
        allies: Array<Variant>,
        equipment: Array<Variant>,
        equipped: Array<Variant>,
        ally_index: i64,
        candidate: i64,
    ) -> Dictionary<Variant, Variant> {
        let current = if ally_index >= 0 && ally_index < equipped.len() as i64 {
            to_int(&equipped.get(ally_index as usize).unwrap_or_default())
        } else {
            0
        };
        let now = effective_stats(&allies, &equipment, &equipped, ally_index);
        let now_atk = to_int(&now.get("atk").unwrap_or_default());
        let now_def = to_int(&now.get("def").unwrap_or_default());
        let base_atk = now_atk - equipment_atk(&equipment, current);
        let base_def = now_def - equipment_def(&equipment, current);
        let target = if candidate >= 0 && candidate < equipment.len() as i64 {
            candidate
        } else {
            current
        };
        let preview_atk = base_atk + equipment_atk(&equipment, target);
        let preview_def = base_def + equipment_def(&equipment, target);
        let mut preview = Dictionary::<Variant, Variant>::new();
        preview.insert("atk", &preview_atk.to_variant());
        preview.insert("def", &preview_def.to_variant());
        let mut delta = Dictionary::<Variant, Variant>::new();
        delta.insert("atk", &(preview_atk - now_atk).to_variant());
        delta.insert("def", &(preview_def - now_def).to_variant());
        let mut out = Dictionary::<Variant, Variant>::new();
        out.insert("current", &current.to_variant());
        out.insert("candidate", &target.to_variant());
        out.insert("changed", &(target != current).to_variant());
        out.insert("now", &now.to_variant());
        out.insert("preview", &preview.to_variant());
        out.insert("delta", &delta.to_variant());
        out.insert(
            "item",
            &GString::from(equipment_name(&equipment, target).as_str()).to_variant(),
        );
        out
    }

    // --- Jobs and skills ---------------------------------------------

    #[func]
    fn jp_state(
        jp: Array<Variant>,
        learned: Array<Variant>,
        jobs: Array<Variant>,
        ally_index: i64,
        job: i64,
        jp_per_level: i64,
        mastery_threshold: i64,
    ) -> Dictionary<Variant, Variant> {
        jp_state(
            &jp,
            &learned,
            &jobs,
            ally_index,
            job,
            jp_per_level,
            mastery_threshold,
        )
    }

    #[func]
    #[allow(clippy::too_many_arguments)]
    fn skill_state(
        jobs: Array<Variant>,
        skills: Array<Variant>,
        jp: Array<Variant>,
        learned: Array<Variant>,
        ally_index: i64,
        job: i64,
        tree_index: i64,
        jp_per_level: i64,
        mastery_threshold: i64,
    ) -> Dictionary<Variant, Variant> {
        skill_state(
            &jobs,
            &skills,
            &jp,
            &learned,
            ally_index,
            job,
            tree_index,
            jp_per_level,
            mastery_threshold,
        )
    }

    #[func]
    fn skill_reason_text(skill: Dictionary<Variant, Variant>) -> GString {
        GString::from(skill_reason_text(&skill).as_str())
    }

    #[func]
    #[allow(clippy::too_many_arguments)]
    fn learn_skill(
        jobs: Array<Variant>,
        skills: Array<Variant>,
        jp: Array<Variant>,
        learned: Array<Variant>,
        ally_index: i64,
        job: i64,
        tree_index: i64,
        jp_per_level: i64,
        mastery_threshold: i64,
    ) -> Dictionary<Variant, Variant> {
        let state = skill_state(
            &jobs,
            &skills,
            &jp,
            &learned,
            ally_index,
            job,
            tree_index,
            jp_per_level,
            mastery_threshold,
        );
        let mut out = Dictionary::<Variant, Variant>::new();
        if state.is_empty() {
            out.insert("ok", &false.to_variant());
            out.insert(
                "reason",
                &GString::from("Skill tidak dikenal.").to_variant(),
            );
            return out;
        }
        let is_learned = state
            .get("learned")
            .and_then(|value| value.try_to::<bool>().ok())
            .unwrap_or(false);
        if is_learned {
            out.insert("ok", &false.to_variant());
            out.insert("reason", &GString::from("Sudah dipelajari.").to_variant());
            return out;
        }
        let reason = text_field(&state, "reason", "");
        if reason == "requires" || reason == "jp" {
            out.insert("ok", &false.to_variant());
            out.insert("reason", &state.get("reason_text").unwrap_or_default());
            return out;
        }
        let mut row = if ally_index >= 0 && ally_index < learned.len() as i64 {
            array_of(learned.get(ally_index as usize).unwrap_or_default())
        } else {
            Array::<Variant>::new()
        };
        let old_mask = if job >= 0 && job < row.len() as i64 {
            to_int(&row.get(job as usize).unwrap_or_default())
        } else {
            0
        };
        let new_mask = old_mask | (1_i64 << tree_index);
        if job >= 0 && job < row.len() as i64 {
            row.set(job as usize, &new_mask.to_variant());
        }
        // Mirror jp_state() after the learned mask was updated: recompute the
        // spent JP with the new mask instead of the stale array.
        let mut total = 0;
        if ally_index >= 0 && ally_index < jp.len() as i64 {
            let jp_row = array_of(jp.get(ally_index as usize).unwrap_or_default());
            if job >= 0 && job < jp_row.len() as i64 {
                total = to_int(&jp_row.get(job as usize).unwrap_or_default());
            }
        }
        let mut spent = 0;
        if job >= 0 && job < jobs.len() as i64 {
            let job_row = jobs.get(job as usize).map(dict_of).unwrap_or_default();
            for entry in array_field(&job_row, "tree").iter_shared() {
                let entry = dict_of(entry);
                let index = int_field(&entry, "index", 0);
                if new_mask & (1_i64 << index) != 0 {
                    spent += int_field(&entry, "jp_cost", 0);
                }
            }
        }
        out.insert("ok", &true.to_variant());
        out.insert("name", &state.get("name").unwrap_or_default());
        out.insert("remaining", &(total - spent).max(0).to_variant());
        out.insert("learned_value", &new_mask.to_variant());
        out
    }

    #[func]
    fn secondary_options(
        allies: Array<Variant>,
        jobs: Array<Variant>,
        secondary: Array<Variant>,
        ally_index: i64,
        no_job: i64,
    ) -> Array<Variant> {
        let primary = int_field(&ally(&allies, ally_index), "primary_job", 0);
        let current = if ally_index >= 0 && ally_index < secondary.len() as i64 {
            to_int(&secondary.get(ally_index as usize).unwrap_or_default())
        } else {
            no_job
        };
        let mut options = Array::<Variant>::new();
        for j in 0..jobs.len() as i64 {
            let name = {
                let entry = jobs.get(j as usize).map(dict_of).unwrap_or_default();
                text_field(&entry, "name", format!("Job {}", j).as_str())
            };
            let mut option = Dictionary::<Variant, Variant>::new();
            option.insert("index", &j.to_variant());
            option.insert("name", &GString::from(name.as_str()).to_variant());
            option.insert(
                "label",
                &GString::from(
                    format!("{}{}", name, if j == primary { " (utama)" } else { "" }).as_str(),
                )
                .to_variant(),
            );
            option.insert("current", &(current == j).to_variant());
            option.insert("disabled", &(j == primary).to_variant());
            option.insert(
                "reason",
                &GString::from(if j == primary {
                    "Job utama tidak bisa dipakai sebagai job sekunder."
                } else {
                    ""
                })
                .to_variant(),
            );
            options.push(&option.to_variant());
        }
        let mut none = Dictionary::<Variant, Variant>::new();
        none.insert("index", &no_job.to_variant());
        none.insert("name", &GString::from("Tidak ada").to_variant());
        none.insert("label", &GString::from("Tidak ada").to_variant());
        none.insert("current", &(current == no_job).to_variant());
        none.insert("disabled", &false.to_variant());
        none.insert("reason", &GString::from("").to_variant());
        options.push(&none.to_variant());
        options
    }

    #[func]
    fn set_secondary(
        allies: Array<Variant>,
        job: i64,
        ally_index: i64,
        no_job: i64,
    ) -> Dictionary<Variant, Variant> {
        let primary = int_field(&ally(&allies, ally_index), "primary_job", 0);
        let mut out = Dictionary::<Variant, Variant>::new();
        if job != no_job && job == primary {
            out.insert("ok", &false.to_variant());
            out.insert(
                "reason",
                &GString::from("Job utama tidak bisa dipakai sebagai job sekunder.").to_variant(),
            );
            return out;
        }
        out.insert("ok", &true.to_variant());
        out.insert("job", &job.to_variant());
        out
    }

    // --- Journal / quests --------------------------------------------

    #[func]
    fn main_quest(quests: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        dict_field(&quests, "main_quest")
    }

    #[func]
    fn main_quest_title(quests: Dictionary<Variant, Variant>) -> GString {
        let quest = dict_field(&quests, "main_quest");
        GString::from(text_field(&quest, "title", "Kristal di Timur").as_str())
    }

    #[func]
    fn main_quest_text(quests: Dictionary<Variant, Variant>) -> GString {
        let quest = dict_field(&quests, "main_quest");
        let stages = array_field(&quest, "stages");
        let mut fallback = "Bicaralah dengan Kakek Vektor di Kampung Vektor.".to_string();
        for stage in stages.iter_shared() {
            let stage = dict_of(stage);
            let flag = stage.get("flag").unwrap_or(Variant::nil());
            if flag.is_nil() {
                fallback = text_field(&stage, "text", fallback.as_str());
            }
        }
        GString::from(fallback.as_str())
    }

    #[func]
    fn side_quest(quests: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        dict_field(&quests, "side_quest")
    }

    #[func]
    fn puzzles(quests: Dictionary<Variant, Variant>) -> Array<Variant> {
        let rows = [
            (
                "vector_gate",
                "Gerbang Vektor",
                "Jumlahkan tiga arus lalu tulis resultan di Jurnal.",
            ),
            (
                "forest_current",
                "Arus Hutan",
                "Pilih dua arus di kolam rahasia Hutan Titik.",
            ),
            (
                "harbor_chart",
                "Bagan Pelabuhan",
                "Hitung dot product dua vektor untuk Kapten Perahu.",
            ),
        ];
        let mut out = Array::<Variant>::new();
        for (id, title, detail) in rows {
            let mut entry = Dictionary::<Variant, Variant>::new();
            entry.insert("id", &id.to_variant());
            entry.insert("title", &title.to_variant());
            entry.insert("detail", &detail.to_variant());
            entry.insert("data", &dict_field(&quests, id).to_variant());
            out.push(&entry.to_variant());
        }
        out
    }

    // --- Maps --------------------------------------------------------

    #[func]
    fn map_count(maps: Array<Variant>) -> i64 {
        maps.len() as i64
    }

    #[func]
    fn map_info(maps: Array<Variant>, index: i64) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::<Variant, Variant>::new();
        if index < 0 || index >= maps.len() as i64 {
            return out;
        }
        let map = maps.get(index as usize).map(dict_of).unwrap_or_default();
        out.insert("index", &index.to_variant());
        out.insert(
            "name",
            &GString::from(text_field(&map, "name", format!("Peta {}", index).as_str()).as_str())
                .to_variant(),
        );
        out.insert("w", &int_field(&map, "w", 0).to_variant());
        out.insert("h", &int_field(&map, "h", 0).to_variant());
        let spawn = map.get("spawn").unwrap_or_else(|| {
            let mut fallback = Array::<Variant>::new();
            fallback.push(&0.0.to_variant());
            fallback.push(&0.0.to_variant());
            fallback.to_variant()
        });
        out.insert("spawn", &spawn);
        out.insert(
            "tiles",
            &map.get("tiles").unwrap_or_else(|| Array::<Variant>::new().to_variant()),
        );
        out
    }
}
