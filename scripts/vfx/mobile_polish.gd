class_name MobilePolish
extends Control
## Safe-area aware touch controls with >= 44 px targets.
##
## Add as a full-rect child of the HUD CanvasLayer and connect action_pressed
## to the existing input intent layer. It never writes gameplay state itself.
## Layout: movement cross bottom-left, action cluster bottom-right.
##
## Port ke Rust (gdext): VvMobilePolish memegang hitungan murni (inset safe
## area dan posisi/ukuran tombol per spec); Button, sinyal, konstanta dan
## @export tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd_).

signal action_pressed(action: String)

const ACTION_SPECS := [
	{"action": "move_up", "label": "▲", "cluster": "move", "cell": Vector2i(1, 0)},
	{"action": "move_left", "label": "◀", "cluster": "move", "cell": Vector2i(0, 1)},
	{"action": "move_down", "label": "▼", "cluster": "move", "cell": Vector2i(1, 1)},
	{"action": "move_right", "label": "▶", "cluster": "move", "cell": Vector2i(2, 1)},
	{"action": "interact", "label": "A", "cluster": "act", "cell": Vector2i(1, 0)},
	{"action": "back", "label": "B", "cluster": "act", "cell": Vector2i(0, 0)},
	{"action": "attack", "label": "Z", "cluster": "act", "cell": Vector2i(1, 1)},
	{"action": "guard", "label": "P", "cluster": "act", "cell": Vector2i(0, 1)},
]

const BUTTON := 48.0
const GAP := 8.0
const MARGIN := 12.0
const MIN_TARGET := 44.0

var _entries: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	resized.connect(_layout)
	_layout()


func _build() -> void:
	var normal := _box(Color(0.04, 0.09, 0.13, 0.55), Color(0.85, 0.70, 0.45, 0.35))
	var pressed := _box(Color(0.22, 0.80, 0.74, 0.45), Color(0.22, 0.80, 0.74, 0.9))
	for spec in ACTION_SPECS:
		var button := Button.new()
		button.name = "Touch_" + String(spec["action"])
		button.text = String(spec["label"])
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover", normal)
		button.add_theme_font_size_override("font_size", 18)
		button.add_theme_color_override("font_color", Color(0.95, 0.91, 0.85))
		var action := String(spec["action"])
		button.pressed.connect(func() -> void: action_pressed.emit(action))
		add_child(button)
		_entries.append({"button": button, "spec": spec})


func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	return box


func _safe_insets() -> Vector2:
	# Browsers expose CSS safe-area env() to the page, not to Godot; only
	# native mobile sessions report a usable safe area here.
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	if ClassDB.class_exists("VvMobilePolish"):
		return ClassDB.class_call_static("VvMobilePolish", "safe_insets", true,
			safe.position, safe.size, screen)
	return _gd_safe_insets(safe, screen)


func _layout() -> void:
	var viewport := size
	if viewport.x <= 0.0 or viewport.y <= 0.0:
		viewport = get_parent_area_size()
	var inset := _safe_insets()
	if ClassDB.class_exists("VvMobilePolish"):
		var cells: Array = ClassDB.class_call_static("VvMobilePolish", "layout",
			ACTION_SPECS, viewport, inset, BUTTON, GAP, MARGIN)
		for i in _entries.size():
			var entry: Dictionary = _entries[i]
			var button: Button = entry["button"]
			button.position = cells[i]["position"]
			button.size = cells[i]["size"]
		return
	_gd_layout(viewport, inset)


func touch_targets() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for entry in _entries:
		var button: Button = entry["button"]
		out.append(Rect2(button.global_position, button.size))
	return out


func action_names() -> Array[String]:
	var out: Array[String] = []
	for entry in _entries:
		out.append(String(entry["spec"]["action"]))
	return out


func min_target_size() -> float:
	var smallest := INF
	for rect in touch_targets():
		smallest = minf(smallest, minf(rect.size.x, rect.size.y))
	return 0.0 if smallest == INF else smallest


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_safe_insets(safe: Rect2i, screen: Vector2i) -> Vector2:
	var left := clampf(float(safe.position.x), 0.0, 40.0)
	var bottom := clampf(float(screen.y - (safe.position.y + safe.size.y)), 0.0, 40.0)
	return Vector2(left, bottom)


func _gd_layout(viewport: Vector2, inset: Vector2) -> void:
	var margin := Vector2(MARGIN, MARGIN) + inset
	var cluster := Vector2(BUTTON * 3.0 + GAP * 2.0, BUTTON * 2.0 + GAP)
	var move_origin := Vector2(margin.x, viewport.y - margin.y - cluster.y)
	var act_origin := Vector2(viewport.x - margin.x - (BUTTON * 2.0 + GAP),
		viewport.y - margin.y - cluster.y)
	for entry in _entries:
		var button: Button = entry["button"]
		var spec: Dictionary = entry["spec"]
		var cell: Vector2i = spec["cell"]
		var origin := move_origin if String(spec["cluster"]) == "move" else act_origin
		button.position = origin + Vector2(cell.x * (BUTTON + GAP), cell.y * (BUTTON + GAP))
		button.size = Vector2(BUTTON, BUTTON)
