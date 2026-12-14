extends Control
## Renders the controller's active page; pointer input advances the same dialogue.
##
## Port ke Rust (gdext): VvExplorationDialogue memegang keputusan murni
## (layout responsif, teks halaman, sumber portrait). Semua pekerjaan node
## (sinyal, tween, label, tekstur) tetap di sini; bila ekstensi tidak dimuat,
## metode jatuh ke implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

@export var speaker_portraits: Dictionary[String, Texture2D]
## Provisional NPC portraits, shown only through the shared development-art
## gate (editor/qa_bridge); production, headless and --legacy-art keep the
## approved map above.
@export var candidate_speaker_portraits: Dictionary[String, Texture2D]
@export var max_panel_width := 720.0
@export var side_gutter := 14.0
@export var compact_width := 520.0
@export var body_height := 88.0
@export var compact_body_height := 108.0
@export var reveal_seconds := 0.28

@onready var _frame: MarginContainer = %Frame
@onready var _portrait: TextureRect = %Portrait
@onready var _speaker: Label = %Speaker
@onready var _body: Label = %Body
@onready var _scroll: ScrollContainer = %BodyScroll
@onready var _position_label: Label = %Position
@onready var _next: Button = %Next
@onready var _shop: Label = %Shop

var _controller: Node
var _last_page := -1
var _last_dialogue := ""
var _reveal: Tween


func _ready() -> void:
	hide()
	_next.pressed.connect(_advance)
	resized.connect(_layout)
	_layout()


func setup(controller: Node) -> void:
	_controller = controller
	_controller.dialogue_opened.connect(_on_opened)
	_controller.dialogue_page_changed.connect(_on_page_changed)
	_controller.dialogue_closed.connect(_on_closed)
	refresh(controller)


func refresh(controller: Node) -> void:
	if not controller.dialogue_active or controller.dialogue_pages.is_empty():
		_reset()
		return
	var page: int = controller.dialogue_index
	var dialogue: String = controller.dialogue_id
	if visible and _last_page == page and _last_dialogue == dialogue:
		return
	_last_page = page
	_last_dialogue = dialogue
	var page_count: int = controller.dialogue_pages.size()
	_speaker.text = controller.dialogue_speaker
	_portrait.texture = portrait_for(_speaker.text)
	_portrait.visible = _portrait.texture != null
	_shop.visible = controller.is_near_merchant() and controller.nearest.get("name") == _speaker.text
	var tonic_price := 0
	if _shop.visible:
		tonic_price = RpgSession.shared().inventory.tonic_price()
	var texts: Dictionary
	if _rust_available():
		texts = ClassDB.class_call_static("VvExplorationDialogue", "page_texts", page, page_count, tonic_price, _shop.visible)
	else:
		texts = _gd_page_texts(page, page_count, tonic_price, _shop.visible)
	if _shop.visible:
		_shop.text = str(texts["shop"])
	if _rust_available():
		_body.text = str(ClassDB.class_call_static("VvExplorationDialogue", "body_page", RustBridge.plain(controller.dialogue_pages), page))
	else:
		_body.text = str(controller.dialogue_pages[clampi(page, 0, page_count - 1)])
	_position_label.text = str(texts["position"])
	_next.text = str(texts["next"])
	show()
	_scroll.set_deferred("scroll_vertical", 0)
	_reveal_text()


## Provisional portraits win only while the shared development-art gate is on.
func portrait_for(speaker: String) -> Texture2D:
	if _rust_available():
		return ClassDB.class_call_static("VvExplorationDialogue", "portrait_source", _plain_dict(speaker_portraits), _plain_dict(candidate_speaker_portraits), speaker, DevelopmentPreview.candidates_enabled())
	return _gd_portrait_for(speaker)


func _layout() -> void:
	var state: Dictionary
	if _rust_available():
		state = ClassDB.class_call_static("VvExplorationDialogue", "layout_state", size.x, side_gutter, max_panel_width, compact_width, body_height, compact_body_height)
	else:
		state = _gd_layout_state()
	var gutter := int(state["gutter"])
	_frame.add_theme_constant_override("margin_left", gutter)
	_frame.add_theme_constant_override("margin_right", gutter)
	_scroll.custom_minimum_size.y = float(state["body_min_height"])
	_portrait.custom_minimum_size = state["portrait_size"]


func _reveal_text() -> void:
	if _reveal != null:
		_reveal.kill()
	if VfTheme.session_reduced_motion or VfMotion.prefers_reduced_motion():
		_body.visible_ratio = 1.0
		return
	_body.visible_ratio = 0.0
	_reveal = create_tween()
	_reveal.tween_property(_body, "visible_ratio", 1.0, reveal_seconds)


func _advance() -> void:
	if _controller != null and _controller.dialogue_active:
		_controller.advance_dialogue()


func _reset() -> void:
	if _reveal != null:
		_reveal.kill()
		_reveal = null
	if visible:
		hide()
	_last_page = -1
	_last_dialogue = ""


func _on_opened(_speaker_name: String, _pages: Array, _source: String) -> void:
	refresh(_controller)


func _on_page_changed(_index: int, _count: int) -> void:
	refresh(_controller)


func _on_closed(_source: String) -> void:
	_reset()


## --- Jembatan Rust + implementasi GDScript asli (fallback) ---


func _rust_available() -> bool:
	return ClassDB.class_exists("VvExplorationDialogue")


## Dictionary bertipe (@export Dictionary[String, Texture2D]) ditolak parameter
## Rust Dictionary<Variant, Variant>; salin dulu ke Dictionary tanpa tipe.
func _plain_dict(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in source:
		out[key] = source[key]
	return out


func _gd_page_texts(page: int, page_count: int, tonic_price: int, shop_visible: bool) -> Dictionary:
	var shop := ""
	if shop_visible:
		shop = "Tonik · %d koin · buka Inventori setelah percakapan" % tonic_price
	return {
		"position": "%d / %d" % [page + 1, page_count],
		"next": "Lanjut ›" if page + 1 < page_count else "Selesai",
		"shop": shop,
	}


func _gd_portrait_for(speaker: String) -> Texture2D:
	if DevelopmentPreview.candidates_enabled():
		var candidate: Texture2D = candidate_speaker_portraits.get(speaker)
		if candidate != null:
			return candidate
	return speaker_portraits.get(speaker)


func _gd_layout_state() -> Dictionary:
	var gutter := roundi(maxf(side_gutter, (size.x - max_panel_width) * 0.5))
	var compact := size.x < compact_width
	return {
		"gutter": gutter,
		"compact": compact,
		"body_min_height": compact_body_height if compact else body_height,
		"portrait_size": Vector2(47, 47) if compact else Vector2(76, 76),
	}
