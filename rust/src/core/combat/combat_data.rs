use godot::prelude::*;

use crate::core::combat::combat_types::VvCombatTypes;

/// Combat catalog built from the legacy v1 contract documents
/// (`data/legacy/v1/party.json` and `data/legacy/v1/items_skills.json`).
///
/// The combat core never reads files on its own: `create()` is pure and tests
/// may feed any contract-shaped Dictionary. `legacy()` stays in the GDScript
/// shim (it loads the documents through LegacyContent) and then calls this.
///
/// The inner classes `Skill`, `AllyDef` and `JobDef` stay in combat_data.gd;
/// this instance stores the same records as plain Dictionaries and the shim
/// mirrors them back into those objects. Skills are `stable_id -> {id, name,
/// cost, power, kind, status}`.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvCombatData {
    base: Base<RefCounted>,
    allies: Array<Variant>,
    jobs: Array<Variant>,
    skills: Dictionary<Variant, Variant>,
    mastery_skill_ids: Array<Variant>,
    equipment: Array<Variant>,
    talismans: Array<Variant>,
    status_effects: Dictionary<Variant, Variant>,
}

const SKILL_ATTACK: i64 = 0;
const SKILL_HEAVY: i64 = 1;
const SKILL_HEAL: i64 = 2;
const SKILL_GUARD: i64 = 3;
const STATUS_BURN: i64 = 1;
const STATUS_POISON: i64 = 2;

/// GDScript `int(value)`: ints first, then floats, bools and numeric text.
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
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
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

/// GDScript `str(value)`.
fn to_str(value: &Variant) -> GString {
    if let Ok(text) = value.try_to::<GString>() {
        return text;
    }
    value.stringify()
}

/// Reads an Array of any element type as a plain Variant array.
fn plain_array(value: &Variant) -> Array<Variant> {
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

fn as_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

/// Copy of a Variant array so the caller never aliases Rust-side storage.
fn copy_array(source: &Array<Variant>) -> Array<Variant> {
    let mut out = Array::<Variant>::new();
    for entry in source.iter_shared() {
        out.push(&entry);
    }
    out
}

/// `_kind_from_name`: contract skill kind -> SkillKind ordinal.
fn kind_from_name(name: &str) -> i64 {
    match name {
        "Heavy" => SKILL_HEAVY,
        "Heal" => SKILL_HEAL,
        "Guard" => SKILL_GUARD,
        _ => SKILL_ATTACK,
    }
}

#[godot_api]
impl VvCombatData {
    /// Port of `from_documents(party_doc, items_doc)`.
    #[func]
    fn create(
        party_doc: Dictionary<Variant, Variant>,
        items_doc: Dictionary<Variant, Variant>,
    ) -> Gd<Self> {
        let mut skills: Dictionary<Variant, Variant> = Dictionary::new();
        for raw in plain_array(&items_doc.get("skills").unwrap_or_default()).iter_shared() {
            let entry = as_dict(&raw);
            let id = entry
                .get("stable_id")
                .map(|value| to_str(&value))
                .unwrap_or_default();
            let mut skill: Dictionary<Variant, Variant> = Dictionary::new();
            skill.insert("id", &id.to_variant());
            skill.insert(
                "name",
                &entry
                    .get("name")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            skill.insert(
                "cost",
                &entry.get("ap_cost").map(|value| to_i64(&value)).unwrap_or(0).to_variant(),
            );
            skill.insert(
                "power",
                &entry.get("power").map(|value| to_i64(&value)).unwrap_or(0).to_variant(),
            );
            let kind_name = entry
                .get("kind")
                .map(|value| to_str(&value))
                .unwrap_or_else(|| GString::from("Attack"));
            skill.insert("kind", &kind_from_name(kind_name.to_string().as_str()).to_variant());
            skill.insert(
                "status",
                &VvCombatTypes::status_from_contract(entry.get("status").unwrap_or_default())
                    .to_variant(),
            );
            skills.insert(&id.to_variant(), &skill.to_variant());
        }

        let mut allies = Array::<Variant>::new();
        for raw in plain_array(&party_doc.get("allies").unwrap_or_default()).iter_shared() {
            let entry = as_dict(&raw);
            let mut ally: Dictionary<Variant, Variant> = Dictionary::new();
            ally.insert(
                "stable_id",
                &entry
                    .get("stable_id")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            ally.insert(
                "index",
                &entry
                    .get("index")
                    .map(|value| to_i64(&value))
                    .unwrap_or(allies.len() as i64)
                    .to_variant(),
            );
            ally.insert(
                "name",
                &entry
                    .get("name")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            ally.insert(
                "role",
                &entry
                    .get("role")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            ally.insert(
                "variant",
                &entry.get("variant").map(|value| to_i64(&value)).unwrap_or(0).to_variant(),
            );
            let stats = entry
                .get("base_stats")
                .map(|value| as_dict(&value))
                .unwrap_or_default();
            ally.insert(
                "max_hp",
                &stats.get("max_hp").map(|value| to_i64(&value)).unwrap_or(1).to_variant(),
            );
            ally.insert(
                "atk",
                &stats.get("atk").map(|value| to_i64(&value)).unwrap_or(0).to_variant(),
            );
            ally.insert(
                "def",
                &stats.get("def").map(|value| to_i64(&value)).unwrap_or(0).to_variant(),
            );
            ally.insert(
                "speed",
                &stats.get("speed").map(|value| to_f64(&value)).unwrap_or(0.0).to_variant(),
            );
            let mut skill_ids = Array::<Variant>::new();
            for id in plain_array(&entry.get("skill_ids").unwrap_or_default()).iter_shared() {
                skill_ids.push(&to_str(&id).to_variant());
            }
            ally.insert("skill_ids", &skill_ids.to_variant());
            allies.push(&ally.to_variant());
        }

        let mut jobs = Array::<Variant>::new();
        for raw in plain_array(&party_doc.get("jobs").unwrap_or_default()).iter_shared() {
            let entry = as_dict(&raw);
            let mut job: Dictionary<Variant, Variant> = Dictionary::new();
            job.insert(
                "index",
                &entry
                    .get("index")
                    .map(|value| to_i64(&value))
                    .unwrap_or(jobs.len() as i64)
                    .to_variant(),
            );
            job.insert(
                "name",
                &entry
                    .get("name")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            job.insert(
                "short",
                &entry
                    .get("short")
                    .map(|value| to_str(&value))
                    .unwrap_or_default()
                    .to_variant(),
            );
            let mut skill_ids = Array::<Variant>::new();
            for id in plain_array(&entry.get("skill_ids").unwrap_or_default()).iter_shared() {
                skill_ids.push(&to_str(&id).to_variant());
            }
            job.insert("skill_ids", &skill_ids.to_variant());
            let mut tree = Array::<Variant>::new();
            for node in plain_array(&entry.get("tree").unwrap_or_default()).iter_shared() {
                tree.push(&node);
            }
            job.insert("tree", &tree.to_variant());
            jobs.push(&job.to_variant());
        }

        let mut mastery_skill_ids = Array::<Variant>::new();
        for id in plain_array(&party_doc.get("mastery_skill_ids").unwrap_or_default()).iter_shared() {
            mastery_skill_ids.push(&to_str(&id).to_variant());
        }
        let mut equipment = Array::<Variant>::new();
        for entry in plain_array(&party_doc.get("equipment").unwrap_or_default()).iter_shared() {
            equipment.push(&entry);
        }
        let mut talismans = Array::<Variant>::new();
        for entry in plain_array(&party_doc.get("talismans").unwrap_or_default()).iter_shared() {
            talismans.push(&entry);
        }
        let mut status_effects: Dictionary<Variant, Variant> = Dictionary::new();
        for entry in plain_array(&party_doc.get("status_effects").unwrap_or_default()).iter_shared() {
            let status = as_dict(&entry);
            let name = status
                .get("name")
                .map(|value| to_str(&value))
                .unwrap_or_default();
            status_effects.insert(&name.to_variant(), &status.to_variant());
        }

        Gd::from_init_fn(|base| Self {
            base,
            allies,
            jobs,
            skills,
            mastery_skill_ids,
            equipment,
            talismans,
            status_effects,
        })
    }

    // --- Mirror accessors (the shim rebuilds its public fields from these) ---

    #[func]
    fn allies_data(&self) -> Array<Variant> {
        copy_array(&self.allies)
    }

    #[func]
    fn jobs_data(&self) -> Array<Variant> {
        copy_array(&self.jobs)
    }

    #[func]
    fn skill_ids(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for key in self.skills.keys_array().iter_shared() {
            out.push(&key);
        }
        out
    }

    #[func]
    fn mastery_data(&self) -> Array<Variant> {
        copy_array(&self.mastery_skill_ids)
    }

    #[func]
    fn equipment_data(&self) -> Array<Variant> {
        copy_array(&self.equipment)
    }

    #[func]
    fn talismans_data(&self) -> Array<Variant> {
        copy_array(&self.talismans)
    }

    #[func]
    fn status_effects_data(&self) -> Dictionary<Variant, Variant> {
        self.status_effects.duplicate_shallow()
    }

    // --- Queries ---------------------------------------------------------

    #[func]
    fn ally_def(&self, index: i64) -> Dictionary<Variant, Variant> {
        if index < 0 || index as usize >= self.allies.len() {
            return Dictionary::new();
        }
        as_dict(&self.allies.get(index as usize).unwrap_or_default())
    }

    #[func]
    fn skill(&self, id: GString) -> Variant {
        self.skills
            .get(&id.to_variant())
            .unwrap_or_else(|| Variant::nil())
    }

    #[func]
    fn base_job(&self, ally: i64) -> i64 {
        let def = self.ally_def(ally);
        if def.is_empty() {
            return 0;
        }
        let role = def.get("role").map(|value| to_str(&value)).unwrap_or_default();
        for job in self.jobs.iter_shared() {
            let job = as_dict(&job);
            let name = job.get("name").map(|value| to_str(&value)).unwrap_or_default();
            if name == role {
                return job.get("index").map(|value| to_i64(&value)).unwrap_or(0);
            }
        }
        0
    }

    #[func]
    fn skills_for_ally(&self, ally: i64) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        let def = self.ally_def(ally);
        if def.is_empty() {
            return out;
        }
        for id in plain_array(&def.get("skill_ids").unwrap_or_default()).iter_shared() {
            if let Some(entry) = self.skills.get(&id.to_variant()) {
                out.push(&entry);
            }
        }
        out
    }

    #[func]
    fn status_turns(&self, status: i64) -> i64 {
        let (name, default) = match status {
            STATUS_BURN => ("Burn", 2),
            STATUS_POISON => ("Poison", 3),
            _ => return 0,
        };
        let entry = self
            .status_effects
            .get(name)
            .map(|value| as_dict(&value))
            .unwrap_or_default();
        entry.get("turns").map(|value| to_i64(&value)).unwrap_or(default)
    }

    #[func]
    fn status_tick(&self, status: i64) -> i64 {
        let (name, default) = match status {
            STATUS_BURN => ("Burn", 4),
            STATUS_POISON => ("Poison", 3),
            _ => return 0,
        };
        let entry = self
            .status_effects
            .get(name)
            .map(|value| as_dict(&value))
            .unwrap_or_default();
        entry
            .get("tick_damage")
            .map(|value| to_i64(&value))
            .unwrap_or(default)
    }
}
