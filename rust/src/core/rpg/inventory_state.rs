use godot::prelude::*;

use crate::core::rpg::result::{variant_i64, VvResult};

/// Port of `core/rpg/inventory_state.gd`: supplies, shop and tonic rules from
/// progression.json#supplies:
///   buy: outside battle, near the merchant, coins >= 5, tonics < 9
///   use: outside battle, tonics > 0, an injured ally exists
/// The tonic heals the most injured ally by hp/max_hp ratio (tie: lowest
/// index). Previews are pure: they never clamp or spend anything.
///
/// The Rust instance owns coins/tonics (plus the catalog numbers pushed in by
/// the shim on every sync). The party is not ported as a Rust collaborator:
/// the shim passes the target scalars and applies `party.heal` itself, exactly
/// like the original file does through the GDScript object.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvInventoryState {
    base: Base<RefCounted>,
    coins: i64,
    tonics: i64,
    in_battle: bool,
    near_merchant: bool,
    max_tonics: i64,
    tonic_price: i64,
    tonic_heal: i64,
}

#[godot_api]
impl VvInventoryState {
    #[func]
    fn create(coins: i64, tonics: i64) -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            coins,
            tonics,
            in_battle: false,
            near_merchant: false,
            max_tonics: 9,
            tonic_price: 5,
            tonic_heal: 20,
        })
    }

    /// Push the GDScript-side state (fields can be written directly) and the
    /// catalog numbers before every call.
    #[func]
    fn sync(
        &mut self,
        coins: i64,
        tonics: i64,
        in_battle: bool,
        near_merchant: bool,
        max_tonics: i64,
        tonic_price: i64,
        tonic_heal: i64,
    ) {
        self.coins = coins;
        self.tonics = tonics;
        self.in_battle = in_battle;
        self.near_merchant = near_merchant;
        self.max_tonics = max_tonics;
        self.tonic_price = tonic_price;
        self.tonic_heal = tonic_heal;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("coins", &self.coins.to_variant());
        out.insert("tonics", &self.tonics.to_variant());
        out
    }

    #[func]
    fn max_tonics(&self) -> i64 {
        self.max_tonics
    }

    #[func]
    fn tonic_price(&self) -> i64 {
        self.tonic_price
    }

    #[func]
    fn tonic_heal(&self) -> i64 {
        self.tonic_heal
    }

    // --- Use -----------------------------------------------------------

    #[func]
    fn reset(&mut self, initial_coins: i64, initial_tonics: i64) -> Dictionary<Variant, Variant> {
        self.coins = initial_coins.max(0);
        self.tonics = initial_tonics.clamp(0, self.max_tonics);
        self.state()
    }

    #[func]
    fn use_preview(
        &self,
        target: i64,
        target_name: GString,
        before: i64,
        maximum: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut preview: Dictionary<Variant, Variant> = Dictionary::new();
        preview.insert("target", &target.to_variant());
        preview.insert("target_name", &GString::new().to_variant());
        preview.insert("before", &0.to_variant());
        preview.insert("max", &0.to_variant());
        preview.insert("after", &0.to_variant());
        preview.insert("heal", &0.to_variant());
        preview.insert("use_reason", &GString::new().to_variant());
        if target >= 0 {
            let after = maximum.min(before + self.tonic_heal);
            preview.insert("target_name", &target_name.to_variant());
            preview.insert("before", &before.to_variant());
            preview.insert("max", &maximum.to_variant());
            preview.insert("after", &after.to_variant());
            preview.insert("heal", &(after - before).to_variant());
        }
        let reason = if self.in_battle {
            "Tonik tidak bisa dipakai saat pertarungan."
        } else if self.tonics <= 0 {
            "Tonik habis."
        } else if target < 0 {
            "Semua anggota ber-HP penuh."
        } else {
            ""
        };
        if !reason.is_empty() {
            preview.insert("use_reason", &GString::from(reason).to_variant());
        }
        preview
    }

    /// Spend one tonic (the shim then heals the party through its own API).
    #[func]
    fn consume_tonic(&mut self) -> i64 {
        self.tonics -= 1;
        self.tonics
    }

    #[func]
    fn use_tonic_result(
        &self,
        target: i64,
        target_name: GString,
        heal: i64,
        after: i64,
    ) -> Dictionary<Variant, Variant> {
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("target", &target.to_variant());
        fields.insert("target_name", &target_name.to_variant());
        fields.insert("heal", &heal.to_variant());
        fields.insert("after", &after.to_variant());
        fields.insert("tonics", &self.tonics.to_variant());
        VvResult::ok(fields)
    }

    // --- Shop ----------------------------------------------------------

    #[func]
    fn buy_preview(&self) -> Dictionary<Variant, Variant> {
        let mut reason = GString::new();
        if self.in_battle {
            reason = "Tidak bisa berbelanja saat pertarungan.".into();
        } else if !self.near_merchant {
            reason = "Belanja hanya di dekat Pedagang Titik (Pasar Titik).".into();
        } else if self.coins < self.tonic_price {
            reason = GString::from(
                format!("Koin kurang: butuh {}, punya {}.", self.tonic_price, self.coins).as_str(),
            );
        } else if self.tonics >= self.max_tonics {
            reason = GString::from(format!("Persediaan tonik penuh ({}).", self.max_tonics).as_str());
        }
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("price", &self.tonic_price.to_variant());
        out.insert("can_buy", &reason.is_empty().to_variant());
        out.insert("buy_reason", &reason.to_variant());
        out.insert("coins", &self.coins.to_variant());
        out.insert("tonics", &self.tonics.to_variant());
        out
    }

    #[func]
    fn buy_tonic(&mut self) -> Dictionary<Variant, Variant> {
        let preview = self.buy_preview();
        let can_buy = preview
            .get("can_buy")
            .map(|value| value.try_to::<bool>().unwrap_or(false))
            .unwrap_or(false);
        if !can_buy {
            let reason = preview
                .get("buy_reason")
                .and_then(|value| value.try_to::<GString>().ok())
                .unwrap_or_default();
            return VvResult::fail(reason, Dictionary::new());
        }
        self.coins -= self.tonic_price;
        self.tonics += 1;
        let mut fields: Dictionary<Variant, Variant> = Dictionary::new();
        fields.insert("coins", &self.coins.to_variant());
        fields.insert("tonics", &self.tonics.to_variant());
        VvResult::ok(fields)
    }

    // --- Currency ------------------------------------------------------

    #[func]
    fn add_coins(&mut self, amount: i64) -> i64 {
        if amount <= 0 {
            return self.coins;
        }
        self.coins += amount;
        self.coins
    }

    #[func]
    fn to_dict(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("coins", &self.coins.to_variant());
        out.insert("tonics", &self.tonics.to_variant());
        out
    }

    #[func]
    fn from_dict(&mut self, data: Dictionary<Variant, Variant>) -> Dictionary<Variant, Variant> {
        if let Some(value) = data.get("coins") {
            self.coins = variant_i64(&value).max(0);
        } else {
            self.coins = self.coins.max(0);
        }
        if let Some(value) = data.get("tonics") {
            self.tonics = variant_i64(&value).clamp(0, self.max_tonics);
        } else {
            self.tonics = self.tonics.clamp(0, self.max_tonics);
        }
        self.state()
    }
}
