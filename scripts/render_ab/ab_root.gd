extends Node
## Phase 3 renderer A/B proof root.
##
## One authoritative ABWorldSim drives two interchangeable renderers:
##   A - layered 2D (renderer_2d.gd)
##   B - isolated Node3D + orthographic Camera3D (renderer_3d.gd)
##
## Keys: 1 = renderer A, 2 = renderer B, M = auto-route on/off, R = reset route,
## C = capture mode (screenshots of both renderers at every route station),
## S = capture now, H = toggle HUD.
##
## Port ke Rust (gdext): VvAbRoot memegang fungsi murni (persentil frame time,
## format key screenshot); node, input, capture dan JS bridge tetap di sini.
## Bila ekstensi tidak dimuat, fungsi jatuh ke implementasi GDScript asli (_gd).

const ABWorldSim = preload("res://scripts/render_ab/world_sim.gd")
const Renderer2D = preload("res://scripts/render_ab/renderer_2d.gd")
const Renderer3D = preload("res://scripts/render_ab/renderer_3d.gd")

var sim: RefCounted
var renderer: Node = null
var renderer_id := "a"
var capture_mode := false
var _capturing := false
var _last_station := -1
var _frame_ms: Dictionary = {"a": [], "b": []}
var _publish_timer := 0.0
var _hud: Label
var _hud_layer: CanvasLayer
var _boot_ms := 0.0
var debug_log := false


func _ready() -> void:
	sim = ABWorldSim.new()
	sim.auto_route = false
	var start_renderer := "a"
	var want_route := false
	var want_capture := false
	if OS.has_feature("web"):
		var query: String = str(JavaScriptBridge.eval("window.location.search"))
		if query.contains("renderer=b"):
			start_renderer = "b"
		want_route = query.contains("autoroute=1")
		want_capture = query.contains("capture=1")
	else:
		for arg in OS.get_cmdline_user_args():
			if arg == "--renderer=b":
				start_renderer = "b"
			elif arg == "--autoroute":
				want_route = true
			elif arg == "--capture":
				want_capture = true
			elif arg == "--log":
				debug_log = true
	_set_renderer(start_renderer)
	_build_hud()
	_last_station = sim.station_index
	if want_route:
		sim.auto_route = true
	if want_capture:
		capture_mode = true
		call_deferred("_capture_pair")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__vvReady = true;")
		JavaScriptBridge.eval("window.__vvABBootMs = performance.now();")
		JavaScriptBridge.eval("window.__vvShots = window.__vvShots || {};")
		JavaScriptBridge.eval("window.__vvCmd = function(c){ (window.__vvCmdQueue = window.__vvCmdQueue || []).push(String(c)); };")
	_publish_state()
	print("[AB] ready renderer=%s map=%d" % [renderer_id, sim.map_index])


func _poll_js_commands() -> void:
	if not OS.has_feature("web"):
		return
	var raw := str(JavaScriptBridge.eval("window.__vvCmdQueue && window.__vvCmdQueue.length ? window.__vvCmdQueue.shift() : ''"))
	if raw != "":
		_run_command(raw)


## QA bridge: lets the browser harness drive the scene deterministically
## without relying on synthetic key events.
func _run_command(cmd: String) -> void:
	match cmd:
		"renderer:a":
			_set_renderer("a")
		"renderer:b":
			_set_renderer("b")
		"route:on":
			sim.auto_route = true
		"route:off":
			sim.auto_route = false
		"route:reset":
			sim.reset_route(true)
			_last_station = sim.station_index
		"capture:on":
			capture_mode = true
			_capture_pair()
		"capture:off":
			capture_mode = false
		"capture:now":
			_capture_pair()
		"shots:clear":
			JavaScriptBridge.eval("window.__vvShots = {}; window.__vvShotKeys = [];")
		"hud:off":
			_hud_layer.visible = false
		"hud:on":
			_hud_layer.visible = true
		_:
			print("[AB] unknown JS command: ", cmd)


func _set_renderer(id: String) -> void:
	if renderer != null:
		remove_child(renderer)
		renderer.free()
		renderer = null
	renderer_id = id
	if id == "b":
		renderer = Renderer3D.new()
	else:
		renderer = Renderer2D.new()
	add_child(renderer)
	renderer.build(sim)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "HUD"
	_hud_layer.layer = 20
	add_child(_hud_layer)
	_hud = Label.new()
	_hud.position = Vector2(12, 8)
	_hud.add_theme_font_size_override("font_size", 14)
	_hud.add_theme_color_override("font_color", Color("#f1e9d8"))
	_hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_hud.add_theme_constant_override("shadow_offset_x", 1)
	_hud.add_theme_constant_override("shadow_offset_y", 1)
	_hud_layer.add_child(_hud)


func _process(delta: float) -> void:
	_poll_js_commands()
	sim.step(delta)
	if debug_log and Engine.get_process_frames() % 60 == 0:
		print("[AB] tick ", sim.get_state())
	if renderer != null:
		renderer.sync(delta)
	var buf: Array = _frame_ms[renderer_id]
	buf.append(delta * 1000.0)
	if buf.size() > 3600:
		buf.pop_front()
	_publish_timer += delta
	if _publish_timer >= 0.25:
		_publish_timer = 0.0
		_publish_state()
	if capture_mode and not _capturing and sim.station_index != _last_station:
		_last_station = sim.station_index
		print("[AB] station %d %s map=%d pos=%.0f,%.0f" % [sim.station_index, sim.station, sim.map_index, sim.player_pos.x, sim.player_pos.y])
		_capture_pair()
	_update_hud()


func _update_hud() -> void:
	if _hud == null:
		return
	var st: Dictionary = sim.get_state()
	var frames: Array = _frame_ms[renderer_id]
	var timing := "p50 ... p95 ..."
	if frames.size() >= 30:
		timing = "p50 %.1f p95 %.1f ms" % [_percentile(frames, 0.5), _percentile(frames, 0.95)]
	_hud.text = "render %s | %s | tile %d,%d | stasiun %s (%d) | portal %d | %d FPS | %s" % [
		renderer_id.to_upper(), st["map_name"], st["tile_x"], st["tile_y"], st["station"],
		st["station_index"], st["portal_uses"], Engine.get_frames_per_second(), timing,
	]


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			_set_renderer("a")
		KEY_2:
			_set_renderer("b")
		KEY_M:
			sim.auto_route = not sim.auto_route
			if sim.auto_route:
				sim.reset_route(false)
		KEY_R:
			sim.reset_route(true)
			_last_station = sim.station_index
		KEY_C:
			capture_mode = not capture_mode
			if capture_mode:
				_capture_pair()
		KEY_S:
			_capture_pair()
		KEY_H:
			_hud_layer.visible = not _hud_layer.visible
		_:
			return
	get_viewport().set_input_as_handled()


# --- Capture -------------------------------------------------------------

func _capture_pair() -> void:
	if _capturing or renderer == null:
		return
	_capturing = true
	var was_auto: bool = bool(sim.auto_route)
	sim.auto_route = false
	for i in range(4):
		await get_tree().process_frame
	print("[AB] capture station=%s renderer=%s stats=%s" % [sim.station, renderer_id, str(renderer.stats())])
	_store_shot("a", sim.station_index, sim.station)
	if renderer_id != "b":
		_set_renderer("b")
		for i in range(4):
			await get_tree().process_frame
		print("[AB] capture station=%s renderer=%s stats=%s" % [sim.station, renderer_id, str(renderer.stats())])
	_store_shot("b", sim.station_index, sim.station)
	if renderer_id != "a":
		_set_renderer("a")
		await get_tree().process_frame
	sim.auto_route = was_auto
	_capturing = false
	_publish_state()


func _store_shot(id: String, station_index: int, station: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var key := _shot_key(station_index, station, id)
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		var png := img.save_png_to_buffer()
		var b64 := Marshalls.raw_to_base64(png)
		JavaScriptBridge.eval("window.__vvShots['%s'] = 'data:image/png;base64,%s';" % [key, b64])
		JavaScriptBridge.eval("window.__vvShotKeys = window.__vvShotKeys || []; window.__vvShotKeys.push('%s');" % key)
	else:
		var dir := "res://evidence/phase3/native"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [dir, key]))


func _shot_key(station_index: int, station: String, id: String) -> String:
	if ClassDB.class_exists("VvAbRoot"):
		return ClassDB.class_call_static("VvAbRoot", "shot_key", station_index, station, id)
	return _gd_shot_key(station_index, station, id)


func _gd_shot_key(station_index: int, station: String, id: String) -> String:
	return "%02d-%s-%s" % [station_index, station.replace("-", "_"), id]


# --- QA state ------------------------------------------------------------

func _publish_state() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var st: Dictionary = sim.get_state()
	st["renderer"] = renderer_id
	st["capture_mode"] = capture_mode
	st["frame_p50_a"] = _percentile(_frame_ms["a"], 0.5)
	st["frame_p95_a"] = _percentile(_frame_ms["a"], 0.95)
	st["frame_p50_b"] = _percentile(_frame_ms["b"], 0.5)
	st["frame_p95_b"] = _percentile(_frame_ms["b"], 0.95)
	st["frame_n_a"] = _frame_ms["a"].size()
	st["frame_n_b"] = _frame_ms["b"].size()
	if renderer != null:
		var rs: Dictionary = renderer.stats()
		st["draw_calls"] = rs.get("draw_calls", -1)
		st["objects"] = rs.get("objects", -1)
		st["primitives"] = rs.get("primitives", -1)
		st["nodes"] = rs.get("nodes", -1)
	st["fps"] = Engine.get_frames_per_second()
	st["viewport_w"] = get_viewport().get_visible_rect().size.x
	st["viewport_h"] = get_viewport().get_visible_rect().size.y
	JavaScriptBridge.eval("window.__vvABState = %s;" % JSON.stringify(st))


func _percentile(values: Array, p: float) -> float:
	if ClassDB.class_exists("VvAbRoot"):
		return ClassDB.class_call_static("VvAbRoot", "percentile", values, p)
	return _gd_percentile(values, p)


func _gd_percentile(values: Array, p: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array = values.duplicate()
	sorted.sort()
	var index := clampi(int(round(p * float(sorted.size() - 1))), 0, sorted.size() - 1)
	return float(sorted[index])
