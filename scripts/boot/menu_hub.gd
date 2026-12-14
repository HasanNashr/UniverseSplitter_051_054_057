extends CanvasLayer
## Menu hub proof: 8 category buttons + detail placeholder + back.
## Runs while the tree is paused (process_mode WHEN_PAUSED).
##
## Port ke Rust (gdext): jumlah kolom grid dan teks detail dipegang VvMenuHub
## bila ekstensi dimuat; jika tidak, jalur jatuh ke implementasi GDScript
## asli (_gd_).

signal closed

const CATEGORIES: Array[String] = [
	"Status",
	"Inventaris",
	"Peralatan",
	"Skill & Job",
	"Progresi",
	"Jurnal",
	"Peta",
	"Pengaturan",
]

var _grid: GridContainer
var _detail: Label
var _first_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_build()
	get_viewport().size_changed.connect(_update_columns)
	_update_columns()
	if _first_button != null:
		_first_button.grab_focus()


func _build() -> void:
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.016, 0.035, 0.055, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)

	var panel := PanelContainer.new()
	margin.add_child(panel)

	var inner := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	inner.add_child(vbox)

	var header := Label.new()
	header.text = "HUB MENU"
	header.add_theme_font_size_override("font_size", 34)
	header.add_theme_color_override("font_color", Color("#d8b478"))
	vbox.add_child(header)

	var subtitle := Label.new()
	subtitle.text = "8 kategori placeholder - data domain diisi agen migrasi terpisah"
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color("#9cb6b8"))
	vbox.add_child(subtitle)

	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_grid)

	for i in CATEGORIES.size():
		var button := Button.new()
		button.text = CATEGORIES[i]
		button.custom_minimum_size = Vector2(180, 76)
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(_on_category.bind(i))
		_grid.add_child(button)
		if i == 0:
			_first_button = button

	_detail = Label.new()
	_detail.text = "Pilih satu kategori."
	_detail.custom_minimum_size = Vector2(0, 48)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_size_override("font_size", 16)
	_detail.add_theme_color_override("font_color", Color("#f1e9d8"))
	vbox.add_child(_detail)

	var back := Button.new()
	back.text = "Kembali (Back)"
	back.custom_minimum_size = Vector2(200, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(_on_back)
	vbox.add_child(back)


func _on_category(index: int) -> void:
	AudioService.click()
	_detail.text = _detail_for(CATEGORIES[index])


func _on_back() -> void:
	AudioService.click()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func _update_columns() -> void:
	if _grid == null:
		return
	_grid.columns = _columns_for(
		float(DisplayServer.window_get_size().x),
		get_viewport().get_visible_rect().size.x
	)


# --- Jembatan Rust / fallback GDScript ---------------------------------

func _columns_for(window_width: float, viewport_width: float) -> int:
	if ClassDB.class_exists("VvMenuHub"):
		return ClassDB.class_call_static("VvMenuHub", "columns_for", window_width, viewport_width)
	return _gd_columns_for(window_width, viewport_width)


func _detail_for(category: String) -> String:
	if ClassDB.class_exists("VvMenuHub"):
		return ClassDB.class_call_static("VvMenuHub", "detail_for", category)
	return _gd_detail_for(category)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_columns_for(window_width: float, viewport_width: float) -> int:
	var width := window_width
	if width <= 0.0:
		width = viewport_width
	return 2 if width < 720.0 else 4


func _gd_detail_for(category: String) -> String:
	return "%s - halaman placeholder. Konten domain datang dari data migrasi." % category
