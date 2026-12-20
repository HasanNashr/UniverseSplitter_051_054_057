mod core;
mod scripts;
#[cfg(debug_assertions)]
mod tests;
#[cfg(debug_assertions)]
mod tools;

use godot::prelude::*;

struct VectorValleyRust;

#[gdextension]
unsafe impl ExtensionLibrary for VectorValleyRust {}

/// Probe class used to verify that the extension loads and registers correctly.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct VvProbe {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvProbe {
    #[func]
    fn ping(&self) -> GString {
        "pong".into()
    }
}
