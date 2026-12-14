use godot::classes::control::FocusMode;
use godot::classes::{Button, Control};
use godot::prelude::*;

/// Pure helpers behind the Phase 8 Vector Flow RPG page tests.
///
/// The runner (Node), the `check`/`eq` assertions and every golden value stay
/// in `tests/ui/rpg_pages.gd`; this class only carries the tree helpers that
/// are pure functions of their inputs.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvRpgPages {
    base: Base<RefCounted>,
}

/// `int(variant)` for meta values: integers first, then floats, then the
/// remaining Variant kinds GDScript's `int()` accepts.
fn meta_as_int(value: &Variant) -> i64 {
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

#[godot_api]
impl VvRpgPages {
    /// `_find_by_meta`: first Button in the tree whose meta `key` equals
    /// `value`, depth-first in child order.
    #[func]
    fn find_by_meta(node: Gd<Node>, key: GString, value: i64) -> Option<Gd<Button>> {
        let key_name = StringName::from(&key);
        if node.is_class("Button") && node.has_meta(&key_name) {
            if meta_as_int(&node.get_meta(&key_name)) == value {
                if let Ok(button) = node.clone().try_cast::<Button>() {
                    return Some(button);
                }
            }
        }
        let children = node.get_children();
        for child in children.iter_shared() {
            if let Some(found) = Self::find_by_meta(child, key.clone(), value) {
                return Some(found);
            }
        }
        None
    }

    /// `_collect_actions`: duplicate visible, focusable Control action names in
    /// traversal order. `seen` is the caller's dictionary, mutated in place.
    #[func]
    fn collect_actions(node: Gd<Node>, seen: Dictionary<Variant, Variant>) -> Array<Variant> {
        let mut seen = seen;
        let mut duplicates = Array::<Variant>::new();
        Self::walk_actions(&node, &mut seen, &mut duplicates);
        duplicates
    }
}

impl VvRpgPages {
    fn walk_actions(
        node: &Gd<Node>,
        seen: &mut Dictionary<Variant, Variant>,
        duplicates: &mut Array<Variant>,
    ) {
        let children = node.get_children();
        for child in children.iter_shared() {
            if child.is_class("Control") {
                if let Ok(control) = child.clone().try_cast::<Control>() {
                    let action = if control.has_meta("vf_action") {
                        control.get_meta("vf_action").stringify()
                    } else {
                        GString::new()
                    };
                    if !action.to_string().is_empty()
                        && control.is_visible_in_tree()
                        && control.get_focus_mode() != FocusMode::NONE
                    {
                        let key = action.to_variant();
                        if seen.contains_key(&key) {
                            duplicates.push(&key);
                        }
                        seen.insert(&key, &true.to_variant());
                    }
                }
            }
            Self::walk_actions(&child, seen, duplicates);
        }
    }
}
