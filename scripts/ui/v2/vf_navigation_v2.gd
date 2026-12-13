class_name VfNavigationV2
extends Control
## Artistic navigation rail for Vector Flow V2.
##
## The scene owns the structure (Wedge above, Entries column below); this
## script fills the entries from the page contract and animates the wedge
## cursor. It reuses the existing page identifiers and emits the same
## selection intent as the legacy rail - no gameplay rewriting.

signal page_selected(page_name: String)

## Page identifiers, same contract as VfMenu.PAGE_ORDER.
@export var page_order: Array[String] = ["journal", "map", "inventory", "gear", "jobs", "party", "settings", "save"]
## Display labels; a missing id falls back to its capitalised identifier.
@export var page_labels: Dictionary = {
	"journal": "Jurnal", "map": "Peta", "inventory": "Inventori",
	"gear": "Perlengkapan", "jobs": "Skill & Job", "party": "Regu",
	"settings": "Setelan", "save": "Simpan",
}
## Page ids without a V2 scene yet: shown disabled so the menu never implies
## an active page while displaying unrelated content (the legacy menu stays
## the functional fallback for them).
@export var unavailable: Array[String] = []
@export var label_size := 26
@export var wedge_color := Color("37cdbc")

var active_page := ""
var _buttons: Array[Button] = []
var _wedge: TextureRect
var _entries: GridContainer
var _wedge_tween: Tween
var reduced_motion := false


func _ready() -> void:
	_wedge = get_node_or_null("Wedge") as TextureRect
	_entries = get_node_or_null("Entries") as GridContainer
	if _entries == null:
		return
	for page_name in page_order:
		var button := Button.new()
		button.name = "Nav" + page_name.capitalize()
		button.text = str(page_labels.get(page_name, page_name.capitalize()))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
		button.theme_type_variation = &"VfRail"
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", label_size)
		button.add_theme_color_override("font_color", Color("94a8ab"))
		button.add_theme_color_override("font_pressed_color", Color("f1e9d8"))
		button.add_theme_color_override("font_hover_color", Color("f1e9d8"))
		button.set_meta("page", page_name)
		button.set_meta("vf_action", "nav." + page_name)
		if unavailable.has(page_name):
			button.disabled = true
			button.text = str(button.text) + "  -"
			button.tooltip_text = "Belum tersedia di menu V2; buka menu lama untuk halaman ini."
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.item_rect_changed.connect(_on_item_rect_changed.bind(button))
		button.pressed.connect(_on_pressed.bind(page_name))
		_entries.add_child(button)
		_buttons.append(button)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


## Marks which page is open. The wedge follows the ACTIVE page; keyboard
## focus is shown separately by the theme's focus underline, so the two states
## never look the same.
func set_active(page_name: String) -> void:
	active_page = page_name
	for button in _buttons:
		button.set_pressed_no_signal(str(button.get_meta("page")) == page_name)
	_update_wedge()


func _on_item_rect_changed(button: Button) -> void:
	if str(button.get_meta("page")) == active_page:
		_update_wedge()


func _update_wedge() -> void:
	var button := _button_for(active_page)
	if _wedge == null or button == null or button.size.y <= 0.0:
		return
	if _wedge_tween != null and _wedge_tween.is_valid():
		_wedge_tween.kill()
	_wedge.size.x = button.size.x
	var target := button.position + Vector2(0.0, (button.size.y - _wedge.size.y) * 0.5)
	if reduced_motion or VfMotion.prefers_reduced_motion():
		_wedge.position = target
	else:
		_wedge_tween = create_tween()
		_wedge_tween.tween_property(_wedge, "position", target, 0.18).set_ease(Tween.EASE_OUT)


func _button_for(page_name: String) -> Button:
	for button in _buttons:
		if str(button.get_meta("page")) == page_name:
			return button
	return null


func focused_page() -> String:
	var focused := get_viewport().gui_get_focus_owner()
	return str(focused.get_meta("page", "")) if focused != null else ""


func focus_first() -> void:
	if not _buttons.is_empty():
		_buttons[0].grab_focus()


func _on_pressed(page_name: String) -> void:
	if unavailable.has(page_name):
		return
	page_selected.emit(page_name)


## Compact layout: the rail must fit a short viewport (764x429 => 181 px), so
## labels shrink but stay full text - never truncated.
func set_compact(compact: bool, narrow: bool) -> void:
	if _entries == null:
		return
	_entries.columns = 2 if narrow else 1
	for button in _buttons:
		button.add_theme_font_size_override("font_size", (14 if narrow else 17) if compact else label_size)
		button.custom_minimum_size = Vector2(0, 31 if narrow else (24 if compact else 42))
	if _wedge != null:
		_wedge.size.y = 22.0 if compact else 46.0
	_update_wedge()
