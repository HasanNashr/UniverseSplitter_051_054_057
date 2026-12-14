use godot::prelude::*;

/// Port of `autoload/app.gd`: scene lifecycle for the Web proof.
///
/// The autoload script stays a Node singleton. This helper owns the light
/// navigation state (container/current scene presence, pending save request,
/// last mark) and decides whether a navigation may run and what mark it
/// produces. The actual scene tree work (queue_free, load, instantiate,
/// add_child) stays in GDScript.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvApp {
    base: Base<RefCounted>,
    container_ready: bool,
    current_scene_ready: bool,
    pending_load: bool,
    pending_slot: i64,
    last_mark: GString,
}

fn file_name(path: &str) -> &str {
    path.rsplit('/').next().unwrap_or(path)
}

/// Mirror `String.get_file().get_basename()`.
fn file_basename(path: &str) -> &str {
    let file = file_name(path);
    match file.rfind('.') {
        Some(index) => &file[..index],
        None => file,
    }
}

#[godot_api]
impl VvApp {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            container_ready: false,
            current_scene_ready: false,
            pending_load: false,
            pending_slot: -1,
            last_mark: GString::from(""),
        })
    }

    /// Push the GDScript-visible fields before every call.
    #[func]
    fn sync(
        &mut self,
        container_ready: bool,
        current_scene_ready: bool,
        pending_load: bool,
        pending_slot: i64,
        last_mark: GString,
    ) {
        self.container_ready = container_ready;
        self.current_scene_ready = current_scene_ready;
        self.pending_load = pending_load;
        self.pending_slot = pending_slot;
        self.last_mark = last_mark;
    }

    #[func]
    fn state(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("container_ready", &self.container_ready.to_variant());
        out.insert(
            "current_scene_ready",
            &self.current_scene_ready.to_variant(),
        );
        out.insert("pending_load", &self.pending_load.to_variant());
        out.insert("pending_slot", &self.pending_slot.to_variant());
        out.insert("last_mark", &self.last_mark.to_variant());
        out
    }

    #[func]
    fn mount(&self, title_path: GString) -> Dictionary<Variant, Variant> {
        self.plan_goto(&title_path)
    }

    #[func]
    fn goto(&self, path: GString) -> Dictionary<Variant, Variant> {
        self.plan_goto(&path)
    }

    #[func]
    fn go_title(&self, title_path: GString) -> Dictionary<Variant, Variant> {
        self.plan_goto(&title_path)
    }

    #[func]
    fn go_field(
        &mut self,
        field_path: GString,
        load_save: bool,
        slot: i64,
    ) -> Dictionary<Variant, Variant> {
        self.pending_load = load_save;
        self.pending_slot = slot;
        let mut plan = self.plan_goto(&field_path);
        plan.insert("pending_load", &self.pending_load.to_variant());
        plan.insert("pending_slot", &self.pending_slot.to_variant());
        plan
    }

    #[func]
    fn mark(&mut self, name: GString) -> Dictionary<Variant, Variant> {
        self.last_mark = name.clone();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("last_mark", &self.last_mark.to_variant());
        out.insert(
            "safe",
            &GString::from(name.to_string().replace('\'', "").as_str()).to_variant(),
        );
        out
    }
}

impl VvApp {
    /// What a navigation needs from the Node shim, plus the mark it will set
    /// once the scene is actually mounted.
    fn plan_goto(&self, path: &GString) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("path", &path.to_variant());
        out.insert("had_scene", &self.current_scene_ready.to_variant());
        if !self.container_ready {
            out.insert("ok", &false.to_variant());
            out.insert(
                "error",
                &GString::from("App.mount() belum dipanggil").to_variant(),
            );
            out.insert("mark", &GString::from("").to_variant());
            return out;
        }
        out.insert("ok", &true.to_variant());
        out.insert("error", &GString::from("").to_variant());
        out.insert(
            "mark",
            &GString::from(format!("scene:{}", file_basename(&path.to_string())).as_str())
                .to_variant(),
        );
        out
    }
}
