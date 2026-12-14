extends Node
## App: scene lifecycle for the Web proof.
## Minimal on purpose (no domain data, no game session yet).

const TITLE_SCENE := "res://scenes/boot/Title.tscn"
const FIELD_SCENE := "res://scenes/world/WorldPhase9.tscn"
const EXPLORATION_V2_SETTING := "vector_flow/use_exploration_v2"

var container: Node = null
var current_scene: Node = null
var pending_load := false
var pending_slot := -1
var last_mark := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('vf2') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_v2", true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('explore2') === '1'")):
			ProjectSettings.set_setting(EXPLORATION_V2_SETTING, true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('environment8') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_regional_composition", true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('lighting9') === '1'")):
			ProjectSettings.set_setting("vector_flow/use_hd2d_lighting", true)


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
	container = target
	goto(TITLE_SCENE)


func goto(path: String) -> void:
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


func go_title() -> void:
	goto(TITLE_SCENE)


func go_field(load_save: bool = false, slot: int = -1) -> void:
	pending_load = load_save
	pending_slot = slot
	goto(FIELD_SCENE)


func mark(name: String) -> void:
	last_mark = name
	if OS.has_feature("web"):
		var safe := name.replace("'", "")
		JavaScriptBridge.eval(
			"window.__vvMarks = window.__vvMarks || {}; window.__vvMarks['%s'] = performance.now();" % safe
		)
