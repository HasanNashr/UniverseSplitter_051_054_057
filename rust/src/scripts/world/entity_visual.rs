use godot::prelude::*;

/// Child lookup behind the reusable field-entity visual.
///
/// EntityVisual stays a Node2D: the entity scenes own the Sprite/Glow/Shadow
/// children and the exported defaults, and only the runtime texture is
/// assigned by the world view. This helper resolves a named child so the
/// accessors have one implementation instead of three copies.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvEntityVisual {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvEntityVisual {
    /// `parent.get_node_or_null(child_name)`; null when missing.
    #[func]
    fn child_of(parent: Gd<Node>, child_name: GString) -> Option<Gd<Node>> {
        let path = NodePath::from(child_name.to_string().as_str());
        parent.get_node_or_null(&path)
    }
}
