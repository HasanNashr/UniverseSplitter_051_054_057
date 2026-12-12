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
var _entries: VBoxContainer


func _ready() -> void:
	_wedge = get_node_or_null("Wedge") as TextureRect
	_entries = get_node_or_null("Entries") as VBoxContainer
	if _entries == null:
		return
	for page_name in page_order:
		var button := Button.new()
		button.name = "Nav" + page_name.capitalize()
		button.text = str(page_labels.get(page_name, page_name.capitalize()))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_ALL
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
		button.focus_entered.connect(_on_focus.bind(button))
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


## The wedge is re-targeted every frame against the live layout, so a resize,
## a deferred layout or a scroll can never leave it on the wrong row.
func _process(delta: float) -> void:
	if _wedge == null or active_page == "":
		return
	var button := _button_for(active_page)
	if button == null or button.size.y <= 0.0:
		return
	var target_y := button.position.y + (button.size.y - _wedge.size.y) * 0.5
	if VfMotion.prefers_reduced_motion():
		_wedge.position.y = target_y
	else:
		_wedge.position.y = lerpf(_wedge.position.y, target_y, clampf(delta * 14.0, 0.0, 1.0))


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


func _on_focus(_button: Button) -> void:
	# Focus feedback is the theme underline; the wedge belongs to the active
	# page so a focused-but-not-open entry never looks selected.
	pass


func _on_pressed(page_name: String) -> void:
	if unavailable.has(page_name):
		return
	page_selected.emit(page_name)


## Compact layout: the rail must fit a short viewport (764x429 => 181 px), so
## labels shrink but stay full text - never truncated.
func set_compact(compact: bool) -> void:
	for button in _buttons:
		button.add_theme_font_size_override("font_size", 17 if compact else label_size)
		button.custom_minimum_size = Vector2(0, 20 if compact else 0)
	if _wedge != null:
		_wedge.size.y = 22.0 if compact else 46.0
