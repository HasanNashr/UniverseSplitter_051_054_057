use godot::prelude::*;

/// Port of `autoload/audio_service.gd`: the game-wide audio director.
///
/// The autoload script stays a Node singleton and keeps the AudioDirector
/// child, the signal connection and every player call. This helper owns the
/// plain state (region table, unlock flag, click counter) and the pure
/// decisions.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvAudioService {
    base: Base<RefCounted>,
    region_ambience: Vec<GString>,
    unlocked: bool,
    click_count: i64,
}

#[godot_api]
impl VvAudioService {
    /// `region_ambience` must be an untyped array; the shim normalises the
    /// typed `Array[String]` through RustBridge.plain first.
    #[func]
    fn create(region_ambience: Array<Variant>) -> Gd<Self> {
        let tracks = region_ambience
            .iter_shared()
            .map(|value| value.try_to::<GString>().unwrap_or_default())
            .collect();
        Gd::from_init_fn(|base| Self {
            base,
            region_ambience: tracks,
            unlocked: false,
            click_count: 0,
        })
    }

    /// Push the GDScript-visible fields before every call.
    #[func]
    fn sync(&mut self, unlocked: bool, click_count: i64) {
        self.unlocked = unlocked;
        self.click_count = click_count;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("unlocked", &self.unlocked.to_variant());
        out.insert("click_count", &self.click_count.to_variant());
        out.insert(
            "region_ambience",
            &self
                .region_ambience
                .iter()
                .map(|track| track.to_variant())
                .collect::<Array<Variant>>()
                .to_variant(),
        );
        out
    }

    #[func]
    fn region_ambience(&self, region: i64) -> GString {
        if self.region_ambience.is_empty() {
            return GString::from("");
        }
        let index = region.clamp(0, self.region_ambience.len() as i64 - 1) as usize;
        self.region_ambience[index].clone()
    }

    /// Count one click. The director unlock/SFX stays in GDScript.
    #[func]
    fn click(&mut self) -> i64 {
        self.click_count += 1;
        self.click_count
    }

    #[func]
    fn status(&self) -> GString {
        if self.unlocked {
            GString::from(format!("audio: unlocked ({} klik)", self.click_count).as_str())
        } else {
            GString::from("audio: belum unlock - klik tombol")
        }
    }
}
