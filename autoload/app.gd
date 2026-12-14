extends Node
## App: scene lifecycle for the Web proof.
## Minimal on purpose (no domain data, no game session yet).
##
## Port ke Rust (gdext): VvApp memegang state navigasi ringan dan keputusan
## alur; hal Node (scene tree, load/instantiate, child) tetap di sini.
## Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli
## (_gd).

const TITLE_SCENE := "res://scenes/boot/Title.tscn"
const FIELD_SCENE := "res://scenes/world/WorldPhase9.tscn"
const EXPLORATION_V2_SETTING := "vector_flow/use_exploration_v2"

var container: Node = null
var current_scene: Node = null
var pending_load := false
var pending_slot := -1
var last_mark := ""

var _rust: Object = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_rust()
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('vf2') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_v2", true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('explore2') === '1'")):
			ProjectSettings.set_setting(EXPLORATION_V2_SETTING, true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('environment8') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_regional_composition", true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('lighting9') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_hd2d_lighting", true)


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvApp"):
		_rust = ClassDB.class_call_static("VvApp", "create")


## Push field Node yang terlihat GDScript sebelum tiap panggilan Rust.
func _sync() -> void:
	if _rust == null:
		return
	_rust.call("sync", container != null, current_scene != null, pending_load, pending_slot, last_mark)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("qa_shot"):
		_capture_qa_shot()
		get_viewport().set_input_as_handled()


func _capture_qa_shot() -> void:
	if not (OS.has_feature("web") and OS.has_feature("qa_bridge")):
		return
	var image := get_viewport().get_texture().get_image()
	var png := image.save_png_to_buffer()
	var data := Marshalls.raw_to_base64(png)
	JavaScriptBridge.eval("window.__vvShot = 'data:image/png;base64,%s';" % data)


func mount(target: Node) -> void:
	if _rust != null:
		container = target
		_sync()
		_apply_goto(_rust.call("mount", TITLE_SCENE))
		return
	_gd_mount(target)


func goto(path: String) -> void:
	if _rust != null:
		_sync()
		_apply_goto(_rust.call("goto", path))
		return
	_gd_goto(path)


func go_title() -> void:
	if _rust != null:
		_sync()
		_apply_goto(_rust.call("go_title", TITLE_SCENE))
		return
	_gd_go_title()


func go_field(load_save: bool = false, slot: int = -1) -> void:
	if _rust != null:
		_sync()
		var plan: Dictionary = _rust.call("go_field", FIELD_SCENE, load_save, slot)
		pending_load = bool(plan["pending_load"])
		pending_slot = int(plan["pending_slot"])
		_apply_goto(plan)
		return
	_gd_go_field(load_save, slot)


func mark(name: String) -> void:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("mark", name)
		last_mark = str(out["last_mark"])
		_web_mark(str(out["safe"]))
		return
	_gd_mark(name)


## Terapkan rencana navigasi dari VvApp; pekerjaan Node tetap di sini.
func _apply_goto(plan: Dictionary) -> void:
	if not bool(plan["ok"]):
		push_error(str(plan["error"]))
		return
	get_tree().paused = false
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	var path := str(plan["path"])
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Gagal memuat scene: " + path)
		return
	current_scene = packed.instantiate()
	container.add_child(current_scene)
	mark(str(plan["mark"]))


func _web_mark(safe: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(
			"window.__vvMarks = window.__vvMarks || {}; window.__vvMarks['%s'] = performance.now();" % safe
		)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_mount(target: Node) -> void:
	container = target
	goto(TITLE_SCENE)


func _gd_goto(path: String) -> void:
	if container == null:
		push_error("App.mount() belum dipanggil")
		return
	get_tree().paused = false
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Gagal memuat scene: " + path)
		return
	current_scene = packed.instantiate()
	container.add_child(current_scene)
	mark("scene:" + path.get_file().get_basename())


func _gd_go_title() -> void:
	goto(TITLE_SCENE)


func _gd_go_field(load_save: bool = false, slot: int = -1) -> void:
	pending_load = load_save
	pending_slot = slot
	goto(FIELD_SCENE)


func _gd_mark(name: String) -> void:
	last_mark = name
	_web_mark(name.replace("'", ""))
