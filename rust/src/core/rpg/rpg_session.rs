use godot::prelude::*;

use crate::core::rpg::result::{dict_dict, variant_f64, variant_i64, variant_str, VvResult};

/// Port of `core/rpg/rpg_session.gd`: facade that binds the pure Phase 8 RPG
/// state together and owns the two-store persistence boundary:
///   * stage_state (slot file) is the authoritative world payload and also
///     carries coins/tonics, exactly like the legacy server DTO;
///   * party/equipment/talisman/job progress/journal/bestiary (local file) are
///     browser-local, exactly like the legacy client's localStorage keys.
/// Inventory and stage coins are synchronised only at the save/load edge.
///
/// RpgSession mostly orchestrates the other Rpg* objects (signals, Callable,
/// static shared instance) so that composition stays in the shim; this class
/// owns the session scalars and the pure decisions: merchant proximity, save
/// slot planning, load envelope checks and the composite snapshot.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRpgSession {
    base: Base<RefCounted>,
    profile_ref: GString,
    current_slot: i64,
    revision: i64,
    position: Vector2,
    spotted_count: i64,
    legacy_raw: GString,
    field_snapshot: Dictionary<Variant, Variant>,
    merchant_override: i64,
    in_battle_flag: bool,
}

const SLOT_MIN: i64 = 1;
const SLOT_MAX: i64 = 3;
const MERCHANT_MAP: i64 = 6;

fn spawn_position() -> Vector2 {
    Vector2::new(32.0, 112.0)
}

fn fail(reason: GString) -> Dictionary<Variant, Variant> {
    VvResult::fail(reason, Dictionary::new())
}

/// Top-level copy: the extra keys are added to the copy, never to the stored
/// snapshot (the nested values are only read, so sharing them is invisible).
fn copy_dictionary(dict: &Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
    let mut out: Dictionary<Variant, Variant> = Dictionary::new();
    for key in dict.keys_array().iter_shared() {
        if let Some(value) = dict.get(&key) {
            out.insert(&key, &value);
        }
    }
    out
}

#[godot_api]
impl VvRpgSession {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            profile_ref: "lokal".into(),
            current_slot: 1,
            revision: 0,
            position: spawn_position(),
            spotted_count: 0,
            legacy_raw: GString::new(),
            field_snapshot: Dictionary::new(),
            merchant_override: -1,
            in_battle_flag: false,
        })
    }

    /// Push the GDScript-visible scalars before every call.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn sync(
        &mut self,
        profile_ref: GString,
        current_slot: i64,
        revision: i64,
        position: Vector2,
        spotted_count: i64,
        legacy_raw: GString,
        field_snapshot: Dictionary<Variant, Variant>,
        merchant_override: i64,
        in_battle: bool,
    ) {
        self.profile_ref = profile_ref;
        self.current_slot = current_slot;
        self.revision = revision;
        self.position = position;
        self.spotted_count = spotted_count;
        self.legacy_raw = legacy_raw;
        self.field_snapshot = field_snapshot;
        self.merchant_override = merchant_override;
        self.in_battle_flag = in_battle;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("profile_ref", &self.profile_ref.to_variant());
        out.insert("current_slot", &self.current_slot.to_variant());
        out.insert("revision", &self.revision.to_variant());
        out.insert("position", &self.position.to_variant());
        out.insert("spotted_count", &self.spotted_count.to_variant());
        out.insert("legacy_raw", &self.legacy_raw.to_variant());
        out.insert("field_snapshot", &self.field_snapshot.to_variant());
        out.insert("merchant_override", &self.merchant_override.to_variant());
        out.insert("in_battle", &self.in_battle_flag.to_variant());
        out
    }

    #[func]
    fn reset_scalars(&mut self) {
        self.revision = 0;
        self.current_slot = 1;
        self.position = spawn_position();
        self.spotted_count = 0;
        self.legacy_raw = GString::new();
        self.field_snapshot.clear();
        self.merchant_override = -1;
        self.in_battle_flag = false;
    }

    #[func]
    fn set_in_battle(&mut self, value: bool) {
        self.in_battle_flag = value;
    }

    #[func]
    fn in_battle(&self) -> bool {
        self.in_battle_flag
    }

    /// `merchant_override` wins when set (QA/tools); otherwise map 6 is the
    /// merchant map.
    #[func]
    fn near_merchant(&self, map_id: i64) -> bool {
        if self.merchant_override >= 0 {
            return self.merchant_override == 1;
        }
        map_id == MERCHANT_MAP
    }

    /// Pure part of `save_slot`: validate the slot and decide which revision
    /// the write expects. Returns `{ok, expected, next_revision}` or a failure
    /// (with `needs_confirmation` when the slot must be confirmed first).
    #[func]
    fn save_plan(
        &self,
        slot: i64,
        overwrite_confirmed: bool,
        exists: bool,
        found_revision: i64,
        backend_file_exists: bool,
    ) -> Dictionary<Variant, Variant> {
        if slot < SLOT_MIN || slot > SLOT_MAX {
            return fail("Slot simpan tidak valid (1-3).".into());
        }
        if !exists && backend_file_exists {
            return fail(
                "Slot ini rusak. Gunakan slot lain agar data lama tetap aman.".into(),
            );
        }
        let mut expected = -1i64;
        let mut next_revision = 1i64;
        if exists {
            if slot == self.current_slot && self.revision > 0 {
                expected = self.revision;
            } else if overwrite_confirmed {
                expected = found_revision;
            } else {
                let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
                fields.insert("needs_confirmation", &true.to_variant());
                return VvResult::fail(
                    GString::from(
                        format!(
                            "Slot {} sudah berisi progres. Konfirmasi sebelum mengganti.",
                            slot
                        )
                        .as_str(),
                    ),
                    fields,
                );
            }
            next_revision = expected + 1;
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("ok", &true.to_variant());
        out.insert("expected", &expected.to_variant());
        out.insert("next_revision", &next_revision.to_variant());
        out
    }

    /// Pure part of `load_slot`: reject another profile's save and expose the
    /// stored world values the shim applies to the live objects.
    #[func]
    fn load_info(
        &self,
        envelope: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let stored_profile = envelope
            .get("profile_ref")
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        if stored_profile != self.profile_ref {
            return fail(GString::from(
                format!("Simpanan milik profil lain ({}).", stored_profile).as_str(),
            ));
        }
        let world = dict_dict(&envelope, "world");
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("world", &world.to_variant());
        fields.insert(
            "revision",
            &envelope
                .get("revision")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                .to_variant(),
        );
        fields.insert(
            "legacy_raw",
            &dict_dict(&envelope, "legacy_raw")
                .get("stage_state")
                .map(|value| variant_str(&value))
                .unwrap_or_default()
                .to_variant(),
        );
        fields.insert(
            "field_snapshot",
            &dict_dict(&envelope, "field_snapshot").to_variant(),
        );
        fields.insert(
            "pos_x",
            &world
                .get("pos_x")
                .map(|value| variant_f64(&value))
                .unwrap_or(32.0)
                .to_variant(),
        );
        fields.insert(
            "pos_y",
            &world
                .get("pos_y")
                .map(|value| variant_f64(&value))
                .unwrap_or(112.0)
                .to_variant(),
        );
        fields.insert(
            "spotted_count",
            &world
                .get("spotted_count")
                .map(|value| variant_i64(&value))
                .unwrap_or(0)
                .to_variant(),
        );
        VvResult::ok(fields)
    }

    /// Composite read-only snapshot (see `RpgSession.snapshot`).
    #[func]
    fn snapshot(
        &self,
        stage: Dictionary<Variant, Variant>,
        party: Dictionary<Variant, Variant>,
        inventory: Dictionary<Variant, Variant>,
        journal: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("profile_ref", &self.profile_ref.to_variant());
        out.insert("slot", &self.current_slot.to_variant());
        out.insert("revision", &self.revision.to_variant());
        out.insert("stage", &stage.to_variant());
        out.insert("party", &party.to_variant());
        out.insert("inventory", &inventory.to_variant());
        out.insert("journal", &journal.to_variant());
        out
    }

    /// Scalar part of `apply_snapshot`; the shim forwards the payloads to the
    /// live objects afterwards.
    #[func]
    fn apply_snapshot(&mut self, data: Dictionary<Variant, Variant>) {
        if let Some(value) = data.get("profile_ref") {
            self.profile_ref = variant_str(&value);
        }
        if let Some(value) = data.get("slot") {
            self.current_slot = variant_i64(&value);
        }
        if let Some(value) = data.get("revision") {
            self.revision = variant_i64(&value);
        }
    }

    /// Guard used by `load_local`: the local envelope must belong to this
    /// profile.
    #[func]
    fn local_profile_ok(&self, envelope: Dictionary<Variant, Variant>) -> bool {
        envelope
            .get("profile_ref")
            .map(|value| variant_str(&value))
            .unwrap_or_default()
            == self.profile_ref
    }

    /// Build the field_snapshot payload that `save_slot` stores: the live
    /// snapshot plus stage/party/map/position.
    #[func]
    fn enrich_field_snapshot(
        &self,
        stage: Dictionary<Variant, Variant>,
        party: Dictionary<Variant, Variant>,
        map_index: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut full = copy_dictionary(&self.field_snapshot);
        full.insert("stage", &stage.to_variant());
        full.insert("party", &party.to_variant());
        full.insert("map_index", &map_index.to_variant());
        full.insert("player_x", &self.position.x.to_variant());
        full.insert("player_y", &self.position.y.to_variant());
        full
    }
}
