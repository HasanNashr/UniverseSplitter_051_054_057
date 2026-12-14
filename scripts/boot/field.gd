extends Node2D
## Field proof stub: placeholder zones, movable player, one portal,
## HUD with local save/load, menu hub, audio status and viewport readout.
##
## Port ke Rust (gdext): aritmetika HUD, siklus zona, dan bentuk data simpanan
## dipegang VvField bila ekstensi dimuat; jika tidak, jalur jatuh ke
## implementasi GDScript asli (_gd_).

const COL_TEAL := Color("#37cdbc")
const COL_IVORY := Color("#f1e9d8")
const COL_GOLD := Color("#d8b478")
const COL_MUTED := Color("#9cb6b8")

const RustBridge = preload("res://core/rust_bridge.gd")

const ZONES: Array[Dictionary] = [
	{
		"name": "Zona A - Padang Placeholder",
		"color": Color("#123b33"),
		"spawn": Vector2(320, 360),
	},
	{
		"name": "Zona B - Gua Placeholder",
		"color": Color("#1a2038"),
		"spawn": Vector2(320, 360),
	},
]

var zone_index := 0
var portal_uses := 0
var near_portal := false
var menu_open := false

var bg: ColorRect
var player: CharacterBody2D
var portal_area: Area2D
var zone_label: Label
var pos_label: Label
var viewport_label: Label
var audio_label: Label
var save_label: Label
var prompt_label: Label
var toast_label: Label
## Menu presentation root: the legacy hub is a CanvasLayer, V2 is a Control.
var hub_layer: Node
var hud_ui: VfHud

var _toast_timer := 0.0
var _qa_timer := 0.0
var _frame_ms: Array[float] = []


func _ready() -> void:
	_build_world()
	_build_hud()
	if App.pending_load:
		App.pending_load = false
		_load_save()
	App.mark("field_ready")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")
	_publish_qa_state()


# --- World -------------------------------------------------------------

func _build_world() -> void:
	bg = ColorRect.new()
	bg.color = ZONES[0]["color"]
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_add_prop(Vector2(180, 160), Vector2(150, 90), Color("#1d4a44"), "Rumah")
	_add_prop(Vector2(560, 520), Vector2(120, 70), Color("#26324f"), "NPC")
	_add_prop(Vector2(820, 160), Vector2(90, 90), Color("#3a2f24"), "Peti")

	_build_portal()
	_build_player()


func _build_portal() -> void:
	portal_area = Area2D.new()
	portal_area.name = "Portal"
	portal_area.position = Vector2(1040, 360)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 56.0
	shape.shape = circle
	portal_area.add_child(shape)

	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([
		Vector2(0, -56), Vector2(40, 0), Vector2(0, 56), Vector2(-40, 0)
	])
	outer.color = Color(0.85, 0.71, 0.47, 0.55)
	portal_area.add_child(outer)

	var inner := Polygon2D.new()
	inner.polygon = PackedVector2Array([
		Vector2(0, -36), Vector2(24, 0), Vector2(0, 36), Vector2(-24, 0)
	])
	inner.color = Color(0.22, 0.8, 0.74, 0.9)
	portal_area.add_child(inner)

	var label := Label.new()
	label.text = "PORTAL"
	label.position = Vector2(-50, -84)
	label.size = Vector2(100, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", COL_GOLD)
	portal_area.add_child(label)

	add_child(portal_area)
	portal_area.body_entered.connect(_on_portal_body_entered)
	portal_area.body_exited.connect(_on_portal_body_exited)


func _build_player() -> void:
	player = CharacterBody2D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/boot/player.gd"))
	player.position = ZONES[0]["spawn"]

	var collision := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 30)
	collision.shape = rect
	player.add_child(collision)

	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)
	])
	body.color = COL_TEAL
	player.add_child(body)

	var label := Label.new()
	label.text = "PEMAIN"
	label.position = Vector2(-50, -46)
	label.size = Vector2(100, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", COL_IVORY)
	player.add_child(label)

	add_child(player)


func _add_prop(pos: Vector2, size: Vector2, color: Color, text: String) -> void:
	var poly := Polygon2D.new()
	poly.position = pos
	poly.polygon = PackedVector2Array([
		Vector2(-size.x / 2, -size.y / 2),
		Vector2(size.x / 2, -size.y / 2),
		Vector2(size.x / 2, size.y / 2),
		Vector2(-size.x / 2, size.y / 2),
	])
	poly.color = color
	add_child(poly)

	var label := Label.new()
	label.text = text
	label.position = pos + Vector2(-size.x / 2, -size.y / 2 - 22)
	label.size = Vector2(size.x, 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", COL_MUTED)
	add_child(label)


# --- HUD ---------------------------------------------------------------

func _build_hud() -> void:
	var packed := load("res://scenes/ui/VectorFlowHud.tscn") as PackedScene
	hud_ui = packed.instantiate() as VfHud
	add_child(hud_ui)
	hud_ui.menu_requested.connect(_open_menu)
	hud_ui.save_requested.connect(_save_game)
	hud_ui.load_requested.connect(_load_save)
	zone_label = hud_ui.zone_label
	pos_label = hud_ui.pos_label
	viewport_label = hud_ui.viewport_label
	audio_label = hud_ui.audio_label
	save_label = hud_ui.save_label
	prompt_label = hud_ui.prompt_label
	toast_label = hud_ui.toast_label
	zone_label.text = str(ZONES[0]["name"])


# --- Input -------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if menu_open:
		return
	if event.is_action_pressed("menu"):
		_open_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and near_portal:
		_use_portal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_save"):
		_save_game()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_load"):
		_load_save()
		get_viewport().set_input_as_handled()


func _on_portal_body_entered(body: Node2D) -> void:
	if body == player:
		near_portal = true
		prompt_label.text = "Tekan E / Space untuk masuk portal"


func _on_portal_body_exited(body: Node2D) -> void:
	if body == player:
		near_portal = false
		prompt_label.text = ""


func _use_portal() -> void:
	portal_uses += 1
	var previous := zone_index
	zone_index = _next_zone(zone_index, ZONES.size())
	player.position = ZONES[zone_index]["spawn"]
	bg.color = ZONES[zone_index]["color"]
	zone_label.text = str(ZONES[zone_index]["name"])
	_show_toast(_portal_toast(previous, zone_index, portal_uses))
	_publish_qa_state()


# --- Menu hub ----------------------------------------------------------

func _open_menu() -> void:
	if menu_open:
		return
	menu_open = true
	AudioService.click()
	audio_label.text = AudioService.status()
	# Presentation is swappable (V2 prototype); the legacy hub is the fallback.
	var hub_path := "res://scenes/boot/MenuHub.tscn"
	if bool(ProjectSettings.get_setting("vector_flow/use_v2", false)) and ResourceLoader.exists("res://scenes/ui/v2/VectorFlowMenuV2.tscn"):
		hub_path = "res://scenes/ui/v2/VectorFlowMenuV2.tscn"
	print("[MENU] open requested; use_v2=", ProjectSettings.get_setting("vector_flow/use_v2", false), " path=", hub_path)
	var hub_scene := load(hub_path) as PackedScene
	hub_layer = hub_scene.instantiate()
	print("[MENU] instantiated ", hub_layer)
	add_child(hub_layer)
	print("[MENU] added; paused=", get_tree().paused)
	if hub_layer.has_signal("closed"):
		hub_layer.closed.connect(_close_menu)
	get_tree().paused = true
	_publish_qa_state()


func _close_menu() -> void:
	get_tree().paused = false
	if is_instance_valid(hub_layer):
		hub_layer.queue_free()
	hub_layer = null
	menu_open = false
	if hud_ui != null:
		hud_ui.focus_menu_button()
	_publish_qa_state()


# --- Save / load -------------------------------------------------------

func _save_game() -> void:
	AudioService.click()
	audio_label.text = AudioService.status()
	var data := _save_values(zone_index, player.position, portal_uses)
	var err := SaveService.save_game(data)
	if err == OK:
		save_label.text = "simpan: OK · %s" % Time.get_datetime_string_from_system()
		_show_toast("Simpanan lokal tersimpan")
	else:
		save_label.text = "simpan: GAGAL · %s" % error_string(err)
		_show_toast("Gagal menyimpan: %s" % error_string(err))
	_publish_qa_state()


func _load_save() -> void:
	var data := SaveService.load_game()
	if data.is_empty():
		save_label.text = "muat: tidak ada simpanan valid"
		_show_toast("Tidak ada simpanan untuk dimuat")
		return
	var spawns: Array = []
	for zone in ZONES:
		spawns.append(zone["spawn"])
	var values := _load_values(data, spawns)
	zone_index = int(values.get("zone", 0))
	player.position = Vector2(
		float(values.get("player_x", 0.0)),
		float(values.get("player_y", 0.0))
	)
	portal_uses = int(values.get("portal_uses", 0))
	bg.color = ZONES[zone_index]["color"]
	zone_label.text = str(ZONES[zone_index]["name"])
	save_label.text = "muat: OK · %s" % str(data.get("saved_at", "?"))
	_show_toast("Simpanan lokal dimuat")
	_publish_qa_state()


# --- Per-frame / viewport ----------------------------------------------

func _process(delta: float) -> void:
	_frame_ms.append(delta * 1000.0)
	if _frame_ms.size() > 600:
		_frame_ms.pop_front()
	if player != null:
		pos_label.text = _player_pos_text(player.position)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.text = ""
	_qa_timer += delta
	if _qa_timer >= 0.25:
		_qa_timer = 0.0
		_publish_qa_state()


func _publish_qa_state() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	if player == null:
		return
	var state := {
		"zone": zone_index,
		"zone_name": ZONES[zone_index]["name"],
		"player_x": player.position.x,
		"player_y": player.position.y,
		"near_portal": near_portal,
		"portal_uses": portal_uses,
		"menu_open": menu_open,
		"audio_unlocked": AudioService.unlocked,
		"audio_clicks": AudioService.click_count,
		"save_exists": SaveService.has_save(),
		"save_persistent": SaveService.is_persistent(),
		"viewport_w": get_viewport().get_visible_rect().size.x,
		"viewport_h": get_viewport().get_visible_rect().size.y,
		"fps": Engine.get_frames_per_second(),
		"frame_p50": _percentile(_frame_ms, 0.5),
		"frame_p95": _percentile(_frame_ms, 0.95),
		"frame_n": _frame_ms.size(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
	}
	JavaScriptBridge.eval("window.__vvState = %s;" % JSON.stringify(state))


func _percentile(values: Array[float], p: float) -> float:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "percentile", RustBridge.plain(values), p)
	return _gd_percentile(values, p)


func _show_toast(message: String) -> void:
	toast_label.text = message
	_toast_timer = 2.5


func _update_viewport() -> void:
	if viewport_label == null:
		return
	var logical := get_viewport().get_visible_rect().size
	var window := DisplayServer.window_get_size()
	viewport_label.text = _viewport_text(logical, window)


# --- Jembatan Rust / fallback GDScript ---------------------------------

func _next_zone(index: int, count: int) -> int:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "next_zone", index, count)
	return _gd_next_zone(index, count)


func _load_values(data: Dictionary, spawns: Array) -> Dictionary:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "load_values", data, spawns)
	return _gd_load_values(data, spawns)


func _save_values(zone: int, player_position: Vector2, uses: int) -> Dictionary:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "save_values", zone, player_position, uses)
	return _gd_save_values(zone, player_position, uses)


func _portal_toast(previous: int, index: int, total: int) -> String:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "portal_toast", previous, index, total)
	return _gd_portal_toast(previous, index, total)


func _player_pos_text(player_position: Vector2) -> String:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "player_pos_text", player_position)
	return _gd_player_pos_text(player_position)


func _viewport_text(logical: Vector2, window: Vector2i) -> String:
	if ClassDB.class_exists("VvField"):
		return ClassDB.class_call_static("VvField", "viewport_text", logical, window)
	return _gd_viewport_text(logical, window)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_percentile(values: Array[float], p: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var index := clampi(int(round(p * float(sorted.size() - 1))), 0, sorted.size() - 1)
	return sorted[index]


func _gd_next_zone(index: int, count: int) -> int:
	if count <= 0:
		return 0
	return (index + 1) % count


func _gd_load_values(data: Dictionary, spawns: Array) -> Dictionary:
	if spawns.is_empty():
		return {"zone": 0, "player_x": 0.0, "player_y": 0.0, "portal_uses": 0}
	var zone := clampi(int(data.get("zone", 0)), 0, spawns.size() - 1)
	var spawn: Vector2 = spawns[zone]
	return {
		"zone": zone,
		"player_x": float(data.get("player_x", spawn.x)),
		"player_y": float(data.get("player_y", spawn.y)),
		"portal_uses": int(data.get("portal_uses", 0)),
	}


func _gd_save_values(zone: int, player_position: Vector2, uses: int) -> Dictionary:
	return {
		"zone": zone,
		"player_x": player_position.x,
		"player_y": player_position.y,
		"portal_uses": uses,
	}


func _gd_portal_toast(previous: int, index: int, total: int) -> String:
	return "Portal %d -> %d (total %d)" % [previous + 1, index + 1, total]


func _gd_player_pos_text(player_position: Vector2) -> String:
	return "pemain: %.0f, %.0f" % [player_position.x, player_position.y]


func _gd_viewport_text(logical: Vector2, window: Vector2i) -> String:
	var orientation := "landscape" if window.x >= window.y else "portrait"
	return "viewport: %dx%d logis | %dx%d jendela | %s" % [
		int(logical.x), int(logical.y), window.x, window.y, orientation
	]
