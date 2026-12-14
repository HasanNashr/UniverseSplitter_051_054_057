use godot::prelude::*;

use crate::core::rpg::result::variant_i64;

/// Port of `scripts/world/region_environment_set.gd`: ordered per-region
/// living-world profiles, one per map index.
///
/// The `.tres` stays the editable surface; this helper owns the lookup rule
/// (first non-null profile whose `map_index` matches).
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRegionEnvironmentSet {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvRegionEnvironmentSet {
    /// First non-null profile for `map_index`, or null.
    #[func]
    fn profile_for(profiles: Array<Variant>, map_index: i64) -> Variant {
        for value in profiles.iter_shared() {
            let Ok(object) = value.try_to::<Gd<Object>>() else {
                continue;
            };
            if variant_i64(&object.get("map_index")) == map_index {
                return value;
            }
        }
        Variant::nil()
    }
}
