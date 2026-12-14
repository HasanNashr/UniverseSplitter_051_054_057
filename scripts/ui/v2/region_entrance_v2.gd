extends Control
## One-shot presentation of a region entry already resolved by the world.
##
## Port ke Rust (gdext): VvRegionEntranceV2 memegang keputusan layout
## (compact, offset band, ukuran font, lebar kartu). Tween dan node tetap di
## sini; bila ekstensi tidak dimuat, layout jatuh ke implementasi asli (_gd).

@export_range(0.0, 3.0, 0.05) var hold_seconds := 1.55
@export_range(0.0, 0.5, 0.01) var reveal_seconds := 0.15
@export_range(0.0, 0.5, 0.01) var fade_seconds := 0.18
@export var compact_width := 620.0
@export var compact_top := 174.0
@export var wide_top := 68.0
@export var max_card_width := 366.0
@export var compact_card_width := 170.0

@onready var _band: CenterContainer = $Band
@onready var _card: PanelContainer = $Band/Card
@onready var _ornament: Control = $Band/Card/Stack/Ornament
@onready var _name_label: Label = $Band/Card/Stack/RegionName
var _reveal: Tween
var _compact_style: StyleBoxFlat


func _ready() -> void:
	resized.connect(_apply_layout)
	_apply_layout()
	hide()


func present(region_name: String, reduce_motion := false) -> void:
	dismiss()
	if region_name.is_empty():
		return
	_name_label.text = region_name
	var reduced := reduce_motion or VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion()
	modulate.a = 1.0 if reduced else 0.0
	show()
	_reveal = create_tween()
	if not reduced:
		_reveal.tween_property(self, "modulate:a", 1.0, reveal_seconds).set_trans(Tween.TRANS_SINE)
	_reveal.tween_interval(hold_seconds)
	if not reduced:
		_reveal.tween_property(self, "modulate:a", 0.0, fade_seconds).set_trans(Tween.TRANS_SINE)
	_reveal.tween_callback(hide)


func dismiss() -> void:
	if _reveal != null and _reveal.is_valid():
		_reveal.kill()
	hide()


## Compact keeps the reveal contextual: a small name pill without the ornament
## or the desktop card width, so it covers as little of the field as possible.
func _apply_layout() -> void:
	var state: Dictionary
	if ClassDB.class_exists("VvRegionEntranceV2"):
		state = ClassDB.class_call_static("VvRegionEntranceV2", "layout_state", size.x, compact_width, compact_top, wide_top, max_card_width, compact_card_width)
	else:
		state = _gd_layout_state()
	var compact := bool(state["compact"])
	_band.offset_top = float(state["band_top"])
	_band.offset_bottom = _band.offset_top
	_ornament.visible = not compact
	_name_label.add_theme_font_size_override("font_size", int(state["name_font"]))
	_card.custom_minimum_size.x = float(state["card_width"])
	if compact:
		_card.add_theme_stylebox_override("panel", _compact_panel())
	else:
		_card.remove_theme_stylebox_override("panel")


func _compact_panel() -> StyleBoxFlat:
	if _compact_style == null:
		_compact_style = StyleBoxFlat.new()
		_compact_style.bg_color = Color(0.035, 0.086, 0.122, 0.86)
		_compact_style.border_width_bottom = 1
		_compact_style.border_color = Color(0.847, 0.706, 0.471, 0.6)
		_compact_style.content_margin_left = 10.0
		_compact_style.content_margin_right = 10.0
		_compact_style.content_margin_top = 3.0
		_compact_style.content_margin_bottom = 4.0
	return _compact_style


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout_state() -> Dictionary:
	var compact := size.x < compact_width
	return {
		"compact": compact,
		"band_top": compact_top if compact else wide_top,
		"name_font": 17 if compact else 25,
		"card_width": minf(compact_card_width, size.x - 28.0) if compact else maxf(0.0, minf(max_card_width, size.x - 28.0)),
	}
