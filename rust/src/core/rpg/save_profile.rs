use godot::prelude::*;

use crate::core::rpg::result::VvResult;

/// Port of `core/rpg/save_profile.gd`: version 2 save envelope and the v1
/// legacy importer.
///
/// Slot envelope (server-shaped, per profile+slot): world position and the
/// stage_state string. Local envelope (browser-local, per profile): party,
/// equipment, talisman, job progress, inventory and journal. Keeping them in
/// separate files means a slot overwrite can never wipe gear or bestiary.
///
/// Envelope assembly and validation are pure and run here; the shim still
/// reads live objects (stage/party/journal) and the clock, and keeps the
/// `import_legacy` object composition because it must return Rpg*-typed shim
/// instances.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvSaveProfile {
    base: Base<RefCounted>,
}

const VERSION: i64 = 2;
const KIND_SLOT: &str = "slot";
const KIND_LOCAL: &str = "local";
const SECRET_KEYS: [&str; 7] = [
    "password", "passwd", "token", "session", "cookie", "secret", "hash",
];
const SLOT_MIN: i64 = 1;
const SLOT_MAX: i64 = 3;

fn is_array(value: &Variant) -> bool {
    value.try_to::<Array<Variant>>().is_ok() || value.try_to::<AnyArray>().is_ok()
}

fn is_dictionary(value: &Variant) -> bool {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .is_ok()
}

fn secret_key(envelope: &Dictionary<Variant, Variant>) -> GString {
    for key in envelope.keys_array().iter_shared() {
        let text = key.stringify().to_string().to_lowercase();
        if SECRET_KEYS.contains(&text.as_str()) {
            return key.stringify();
        }
    }
    GString::new()
}

fn fail(reason: GString) -> Dictionary<Variant, Variant> {
    VvResult::fail(reason, Dictionary::new())
}

fn ok() -> Dictionary<Variant, Variant> {
    VvResult::ok(Dictionary::new())
}

#[godot_api]
impl VvSaveProfile {
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn build_slot(
        profile_ref: GString,
        slot: i64,
        revision: i64,
        map_id: i64,
        map_name: GString,
        stage_state: GString,
        pos_x: f64,
        pos_y: f64,
        spotted_count: i64,
        legacy_raw: GString,
        saved_at: GString,
    ) -> Dictionary<Variant, Variant> {
        let mut world: Dictionary<Variant, Variant> = Dictionary::new();
        world.insert("map_id", &map_id.to_variant());
        world.insert("map_name", &map_name.to_variant());
        world.insert("pos_x", &pos_x.to_variant());
        world.insert("pos_y", &pos_y.to_variant());
        world.insert("spotted_count", &spotted_count.max(0).to_variant());
        world.insert("stage_state", &stage_state.to_variant());
        let mut envelope: Dictionary<Variant, Variant> = Dictionary::new();
        envelope.insert("version", &VERSION.to_variant());
        envelope.insert("kind", &KIND_SLOT.to_variant());
        envelope.insert("profile_ref", &profile_ref.to_variant());
        envelope.insert("slot", &slot.to_variant());
        envelope.insert("revision", &revision.max(0).to_variant());
        envelope.insert("saved_at", &saved_at.to_variant());
        envelope.insert("world", &world.to_variant());
        if !legacy_raw.is_empty() {
            let mut legacy: Dictionary<Variant, Variant> = Dictionary::new();
            legacy.insert("stage_state", &legacy_raw.to_variant());
            envelope.insert("legacy_raw", &legacy.to_variant());
        }
        envelope
    }

    #[func]
    fn build_local(
        profile_ref: GString,
        party: Dictionary<Variant, Variant>,
        journal: Dictionary<Variant, Variant>,
        settings_ref: GString,
        saved_at: GString,
    ) -> Dictionary<Variant, Variant> {
        let mut envelope: Dictionary<Variant, Variant> = Dictionary::new();
        envelope.insert("version", &VERSION.to_variant());
        envelope.insert("kind", &KIND_LOCAL.to_variant());
        envelope.insert("profile_ref", &profile_ref.to_variant());
        envelope.insert("saved_at", &saved_at.to_variant());
        envelope.insert("party", &party.to_variant());
        envelope.insert("journal", &journal.to_variant());
        envelope.insert("settings_ref", &settings_ref.to_variant());
        envelope
    }

    #[func]
    fn validate_slot(envelope: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let secret = secret_key(&envelope);
        if !secret.is_empty() {
            return fail(GString::from(
                format!("Simpanan tidak boleh memuat kredensial ({}).", secret).as_str(),
            ));
        }
        let version = envelope
            .get("version")
            .map(|value| crate::core::rpg::result::variant_i64(&value))
            .unwrap_or(0);
        if version != VERSION {
            return fail(GString::from(
                format!("Versi simpanan tidak dikenal (butuh v{}).", VERSION).as_str(),
            ));
        }
        let kind = envelope
            .get("kind")
            .map(|value| crate::core::rpg::result::variant_str(&value))
            .unwrap_or_default();
        if kind.to_string() != KIND_SLOT {
            return fail("Jenis simpanan bukan slot.".into());
        }
        let profile_ref = envelope
            .get("profile_ref")
            .map(|value| crate::core::rpg::result::variant_str(&value))
            .unwrap_or_default();
        if profile_ref.is_empty() {
            return fail("Profil simpanan kosong.".into());
        }
        let slot = envelope
            .get("slot")
            .map(|value| crate::core::rpg::result::variant_i64(&value))
            .unwrap_or(0);
        if slot < SLOT_MIN || slot > SLOT_MAX {
            return fail("Slot simpan tidak valid (1-3).".into());
        }
        let revision = envelope
            .get("revision")
            .map(|value| crate::core::rpg::result::variant_i64(&value))
            .unwrap_or(-1);
        if revision < 0 {
            return fail("Revisi simpanan tidak valid.".into());
        }
        let world = envelope.get("world").unwrap_or_else(Variant::nil);
        if !is_dictionary(&world) {
            return fail("Bagian world simpanan tidak ada.".into());
        }
        let world = world
            .try_to::<Dictionary<Variant, Variant>>()
            .unwrap_or_default();
        match world.get("stage_state") {
            Some(value) if value.try_to::<GString>().is_ok() => {}
            _ => return fail("stage_state simpanan tidak ada.".into()),
        }
        // Modern slot extensions are optional for older saves, but malformed
        // embedded payloads must be rejected before any live state is mutated.
        if envelope.contains_key("party") != envelope.contains_key("journal") {
            return fail("Data regu/jurnal slot tidak lengkap.".into());
        }
        if envelope.contains_key("party") {
            let party = envelope.get("party").unwrap_or_else(Variant::nil);
            let journal = envelope.get("journal").unwrap_or_else(Variant::nil);
            if !is_dictionary(&party) || !is_dictionary(&journal) {
                return fail("Data regu/jurnal slot tidak valid.".into());
            }
            let party = party
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            for key in ["hp", "equipped", "secondary"] {
                let value = party.get(key).unwrap_or_else(Variant::nil);
                if !is_array(&value) {
                    return fail("Data regu slot tidak valid.".into());
                }
            }
            match party.get("job_progress") {
                Some(value) if is_dictionary(&value) => {}
                _ => return fail("Data skill slot tidak valid.".into()),
            }
            let journal = journal
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            let discovered = journal
                .get("discovered_maps")
                .unwrap_or_else(Variant::nil);
            if !is_array(&discovered) {
                return fail("Peta jurnal slot tidak valid.".into());
            }
            for key in ["bestiary_seen", "bestiary_defeated", "granted_rewards"] {
                let value = journal.get(key).unwrap_or_else(Variant::nil);
                if !is_dictionary(&value) {
                    return fail("Jurnal slot tidak valid.".into());
                }
            }
        }
        if envelope.contains_key("field_snapshot") {
            let snapshot = envelope
                .get("field_snapshot")
                .unwrap_or_else(Variant::nil);
            if !is_dictionary(&snapshot) {
                return fail("Data eksplorasi slot tidak valid.".into());
            }
            let snapshot = snapshot
                .try_to::<Dictionary<Variant, Variant>>()
                .unwrap_or_default();
            for key in ["chest_taken", "visited", "talked"] {
                let value = snapshot.get(key).unwrap_or_else(|| {
                    let empty: Array<Variant> = Array::new();
                    empty.to_variant()
                });
                if !is_array(&value) {
                    return fail("Data eksplorasi slot tidak valid.".into());
                }
            }
        }
        ok()
    }

    #[func]
    fn validate_local(envelope: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        let secret = secret_key(&envelope);
        if !secret.is_empty() {
            return fail(GString::from(
                format!("Data lokal tidak boleh memuat kredensial ({}).", secret).as_str(),
            ));
        }
        let version = envelope
            .get("version")
            .map(|value| crate::core::rpg::result::variant_i64(&value))
            .unwrap_or(0);
        if version != VERSION {
            return fail(GString::from(
                format!("Versi data lokal tidak dikenal (butuh v{}).", VERSION).as_str(),
            ));
        }
        let kind = envelope
            .get("kind")
            .map(|value| crate::core::rpg::result::variant_str(&value))
            .unwrap_or_default();
        if kind.to_string() != KIND_LOCAL {
            return fail("Jenis data lokal tidak dikenal.".into());
        }
        let profile_ref = envelope
            .get("profile_ref")
            .map(|value| crate::core::rpg::result::variant_str(&value))
            .unwrap_or_default();
        if profile_ref.is_empty() {
            return fail("Profil data lokal kosong.".into());
        }
        for key in ["party", "journal"] {
            let value = envelope.get(key).unwrap_or_else(Variant::nil);
            if !is_dictionary(&value) {
                return fail(GString::from(
                    format!("Bagian {} data lokal tidak ada.", key).as_str(),
                ));
            }
        }
        ok()
    }

    #[func]
    fn secret_key_of(envelope: Dictionary<Variant, Variant>) -> GString {
        secret_key(&envelope)
    }
}
