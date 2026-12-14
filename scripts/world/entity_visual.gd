extends Node2D
## Reusable field-entity visual (Phase 15 editor-first pass).
##
## Entity scenes under scenes/world/entities/ own the node structure
## (Sprite/Glow/Shadow Sprite2D) and the editor-tunable defaults. The world
## view instances the scene and only assigns the runtime-generated texture.
## Exports mirror the values the legacy code-built node used, so a scene
## instance renders exactly like the old node and can be tuned per entity in
## the Inspector without touching the view script.
##
## Port ke Rust (gdext): pencarian child bernama dihitung VvEntityVisual bila
## ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_). @export dan struktur scene tetap di sini.

## Rendered height of the sprite in world pixels (0 = keep the texture size).
@export var visual_height := 16.0
## Offset applied to the sprite after fitting (legacy per-kind anchor tweak).
@export var sprite_offset := Vector2.ZERO
## Scale of the ground shadow; Vector2.ONE keeps the legacy height-derived scale.
@export var shadow_scale := Vector2.ONE
## Glow tint for props that emit light (portals).
@export var glow_color := Color(0.2, 0.9, 0.8, 0.22)
## Glow ellipse scale.
@export var glow_scale := Vector2(1.2, 0.8)


func sprite() -> Sprite2D:
	if ClassDB.class_exists("VvEntityVisual"):
		return ClassDB.class_call_static("VvEntityVisual", "child_of", self, "Sprite") as Sprite2D
	return _gd_sprite()


func shadow() -> Sprite2D:
	if ClassDB.class_exists("VvEntityVisual"):
		return ClassDB.class_call_static("VvEntityVisual", "child_of", self, "Shadow") as Sprite2D
	return _gd_shadow()


func glow() -> Sprite2D:
	if ClassDB.class_exists("VvEntityVisual"):
		return ClassDB.class_call_static("VvEntityVisual", "child_of", self, "Glow") as Sprite2D
	return _gd_glow()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_sprite() -> Sprite2D:
	return get_node_or_null("Sprite") as Sprite2D


func _gd_shadow() -> Sprite2D:
	return get_node_or_null("Shadow") as Sprite2D


func _gd_glow() -> Sprite2D:
	return get_node_or_null("Glow") as Sprite2D
