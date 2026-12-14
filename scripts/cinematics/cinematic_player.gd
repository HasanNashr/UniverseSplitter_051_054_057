class_name CinematicPlayer
extends Control
## Plays a CinematicScript through an AnimationPlayer timeline.
##
## Phases mirror the legacy Rust cutscene: PAN (camera moves east), INSERT
## (anime shot sequence), RETURN (camera back to the player). Skip is active in
## every phase through both the on-screen button and Esc/ui_cancel, and every
## exit path (watched or skipped) marks the story step exactly once.
##
## Integration API (host scenes only need to add the scene and connect):
##   var cine := preload("res://scenes/cinematics/KristalTimur.tscn").instantiate()
##   add_child(cine)
##   cine.play(EastCrystalScript.build(), ledger)
##   cine.finished.connect(_on_cinematic_finished)
##
## Port ke Rust (gdext): VvCinematicPlayer membangun timeline Animation dari
## CinematicScript dan memetakan nama fase; Control ini tetap memegang node
## scene, signal, state machine fase dan AnimationPlayer. Bila ekstensi tidak
## dimuat, metode jatuh ke implementasi GDScript asli (_gd).

signal started(script_id: String)
signal phase_changed(phase: int)
signal shot_changed(index: int)
signal cue_fired(kind: String, cue_id: String)
signal skipped(phase: int, phase_name: String)
signal finished(did_skip: bool, first_time: bool)
signal story_flag_set(flag_name: String, first_time: bool)

enum Phase { NONE, PAN, INSERT, RETURN, DONE }

const ANIMATION_NAME := "east_crystal"

@export var pause_tree := true
@export var skip_with_escape := true
@export var reduced_motion := false

## Timeline proxies. Animation tracks target properties on this root node;
## the setters forward into the SubViewport (AnimationPlayer cannot resolve
## node paths that cross a SubViewport boundary).
@export var shot_index := 0:
	set(value):
		shot_index = value
		if shot_stage != null:
			shot_stage.active_shot = value
@export var camera_position := Vector2(640, 360):
	set(value):
		camera_position = value
		if camera != null:
			camera.position = value
@export var camera_zoom := Vector2.ONE:
	set(value):
		camera_zoom = value
		if camera != null:
			camera.zoom = value

var script_data: CinematicScript
var ledger: CinematicLedger
var phase := Phase.NONE
var last_skip_reason := ""

@onready var world_viewport: SubViewport = $WorldViewport
@onready var stage_view: TextureRect = $StageView
@onready var ui_layer: CanvasLayer = $UiLayer
@onready var shot_stage: ShotStage = $WorldViewport/ShotLayer/ShotStage
@onready var camera: Camera2D = $WorldViewport/ShotLayer/Camera2D
@onready var subtitle: Label = $UiLayer/Subtitle
@onready var skip_button: Button = $UiLayer/SkipButton
@onready var fade: ColorRect = $UiLayer/Fade
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var audio: AudioDirector = $AudioDirector

var _previous_paused := false
var _previous_focus: Control = null
var _marked := false
var _first_time := false
var _base_camera := Vector2(640, 360)
var _library: AnimationLibrary
## True when the scene already ships the baked timeline (tools/bake_cinematic_timeline.gd).
var _authored := false

var _rust: Object = null


func _init() -> void:
	if ClassDB.class_exists("VvCinematicPlayer"):
		_rust = ClassDB.class_call_static("VvCinematicPlayer", "create")


func _ready() -> void:
	visible = false
	ui_layer.visible = false
	stage_view.texture = world_viewport.get_texture()
	skip_button.pressed.connect(_on_skip_pressed)
	animation_player.animation_finished.connect(_on_animation_finished)
	if animation_player.has_animation_library(""):
		_library = animation_player.get_animation_library("")
	else:
		_library = AnimationLibrary.new()
		animation_player.add_animation_library("", _library)
	_authored = _library.has_animation(ANIMATION_NAME)


## Start the cinematic. The node must be inside the tree (ready) already.
func play(p_script: CinematicScript, p_ledger: CinematicLedger = null) -> void:
	if p_script == null:
		return
	if phase != Phase.NONE and phase != Phase.DONE:
		return
	if not is_node_ready():
		push_error("CinematicPlayer.play() butuh node yang sudah masuk tree")
		return
	script_data = p_script
	ledger = p_ledger if p_ledger != null else CinematicLedger.new()
	_marked = false
	_first_time = false
	last_skip_reason = ""
	_previous_paused = get_tree().paused
	_previous_focus = get_viewport().gui_get_focus_owner()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_tree:
		get_tree().paused = true
	visible = true
	ui_layer.visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	skip_button.visible = true
	skip_button.disabled = false
	subtitle.text = ""
	fade.modulate = Color(0, 0, 0, 0)
	shot_stage.motion_enabled = not reduced_motion
	shot_index = 0
	shot_stage.crystal_light = 1.0
	camera_position = _base_camera
	camera_zoom = Vector2.ONE
	if _library.has_animation(ANIMATION_NAME) and not _authored:
		_library.remove_animation(ANIMATION_NAME)
	if not _authored:
		_library.add_animation(ANIMATION_NAME, _build_animation())
	_phase_set(Phase.PAN)
	animation_player.play(ANIMATION_NAME)
	started.emit(script_data.id)


## Skip the cinematic. Safe in every phase; the story step is marked once.
func request_skip(reason: String = "api") -> void:
	if phase == Phase.NONE or phase == Phase.DONE:
		return
	last_skip_reason = reason
	var at := phase
	animation_player.stop()
	_mark_story_once()
	_restore_camera_instant()
	skipped.emit(at, _phase_name(at))
	_finish(true)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value


func detect_reduced_motion() -> bool:
	if OS.has_feature("web"):
		var result: Variant = JavaScriptBridge.eval(
			"window.matchMedia ? window.matchMedia('(prefers-reduced-motion: reduce)').matches : false"
		)
		return bool(result)
	return false


func is_playing() -> bool:
	return phase != Phase.NONE and phase != Phase.DONE


func phase_name() -> String:
	return _phase_name(phase)


# --- Input --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not skip_with_escape or not is_playing():
		return
	var escape := event.is_action_pressed("ui_cancel")
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE):
			escape = true
	if escape:
		get_viewport().set_input_as_handled()
		request_skip("escape")


func _on_skip_pressed() -> void:
	request_skip("button")


# --- Timeline -----------------------------------------------------------

## Public so tools/bake_cinematic_timeline.gd can author it into the scene.
func build_timeline() -> Animation:
	return _build_animation()


func _build_animation() -> Animation:
	if _rust != null:
		return _rust.call("build_timeline", script_data, reduced_motion, _base_camera)
	return _gd_build_animation()


func _gd_build_animation() -> Animation:
	var anim := Animation.new()
	anim.length = script_data.duration()
	anim.loop_mode = Animation.LOOP_NONE

	# Cue tracks: one method track per cue kind so cues that share a timestamp
	# (e.g. phase + subtitle at the insert start) never overwrite each other.
	var cue_tracks := {}
	for kind in [
		CinematicScript.KIND_PHASE, CinematicScript.KIND_SUBTITLE,
		CinematicScript.KIND_SFX, CinematicScript.KIND_MUSIC,
		CinematicScript.KIND_AMBIENCE, CinematicScript.KIND_FLAG,
	]:
		var track := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(track, NodePath("."))
		cue_tracks[kind] = track
	for cue in script_data.cues:
		var kind := str(cue["kind"])
		if not cue_tracks.has(kind):
			continue
		anim.track_insert_key(cue_tracks[kind], maxf(0.01, float(cue["at"])), {
			"method": "_on_cue",
			"args": [kind, str(cue["id"])],
		})

	# Shot visibility (discrete int forwarded to ShotStage.active_shot).
	var shot_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(shot_track, NodePath(".:shot_index"))
	anim.track_set_interpolation_type(shot_track, Animation.INTERPOLATION_NEAREST)
	anim.value_track_set_update_mode(shot_track, Animation.UPDATE_DISCRETE)
	anim.track_insert_key(shot_track, 0.0, 0)
	for shot in script_data.shots:
		anim.track_insert_key(shot_track, float(shot["start"]), int(shot["index"]))
	anim.track_insert_key(shot_track, script_data.return_start() + 0.01, -1)

	# Camera position and zoom.
	var cam_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(cam_track, NodePath(".:camera_position"))
	var zoom_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(zoom_track, NodePath(".:camera_zoom"))
	anim.track_insert_key(cam_track, 0.0, _base_camera)
	anim.track_insert_key(zoom_track, 0.0, Vector2.ONE)
	if reduced_motion:
		_add_camera_key(anim, cam_track, zoom_track, 0.01, _base_camera, Vector2.ONE)
	else:
		_add_camera_key(anim, cam_track, zoom_track, script_data.pan_duration,
			_base_camera + Vector2(script_data.pan_px, 0.0), Vector2.ONE * 1.04)
	for shot in script_data.shots:
		var index := int(shot["index"])
		# Offset by 0.01 s so a shot's first key never overwrites the previous
		# segment's last key at the same timestamp (the fade hides the cut).
		var start := float(shot["start"]) + 0.01
		var end := float(shot["end"])
		var center: Vector2 = shot["camera"]
		if index == 0 and not reduced_motion:
			# Shot 0 continues the legacy eastward pan instead of jumping back.
			center = _base_camera + Vector2(script_data.pan_px, 0.0)
		if reduced_motion:
			_add_camera_key(anim, cam_track, zoom_track, start, center, Vector2.ONE)
			_add_camera_key(anim, cam_track, zoom_track, end, center, Vector2.ONE)
		else:
			_add_camera_key(anim, cam_track, zoom_track, start, center, Vector2.ONE * float(shot["zoom_from"]))
			var drift: Vector2 = shot["drift"]
			_add_camera_key(anim, cam_track, zoom_track, end,
				center + drift, Vector2.ONE * float(shot["zoom_to"]))
	_add_camera_key(anim, cam_track, zoom_track, script_data.return_start() + 0.01, _base_camera, Vector2.ONE)
	_add_camera_key(anim, cam_track, zoom_track, script_data.duration(), _base_camera, Vector2.ONE)

	# Crystal light (float on ShotStage.crystal_light).
	var light_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(light_track, NodePath("WorldViewport/ShotLayer/ShotStage:crystal_light"))
	anim.track_insert_key(light_track, 0.0, 1.0)
	for cue in script_data.cues_of(CinematicScript.KIND_CRYSTAL):
		anim.track_insert_key(light_track, float(cue["at"]), float(cue["data"].get("value", 1.0)))

	# Fade to black at shot cuts (and back in at the start).
	var fade_track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(fade_track, NodePath("UiLayer/Fade:modulate"))
	anim.track_insert_key(fade_track, 0.0, Color(0, 0, 0, 1))
	anim.track_insert_key(fade_track, 0.5, Color(0, 0, 0, 0))
	anim.track_insert_key(fade_track, script_data.insert_start() - 0.05, Color(0, 0, 0, 0))
	anim.track_insert_key(fade_track, script_data.insert_start() + 0.01, Color(0, 0, 0, 1))
	anim.track_insert_key(fade_track, script_data.insert_start() + 0.35, Color(0, 0, 0, 0))
	for shot in script_data.shots:
		var start := float(shot["start"])
		if start <= script_data.insert_start() + 0.02:
			continue
		anim.track_insert_key(fade_track, start - 0.05, Color(0, 0, 0, 0))
		anim.track_insert_key(fade_track, start + 0.01, Color(0, 0, 0, 1))
		anim.track_insert_key(fade_track, start + 0.35, Color(0, 0, 0, 0))
	anim.track_insert_key(fade_track, script_data.return_start() - 0.05, Color(0, 0, 0, 0))
	anim.track_insert_key(fade_track, script_data.return_start() + 0.01, Color(0, 0, 0, 1))
	anim.track_insert_key(fade_track, script_data.return_start() + 0.35, Color(0, 0, 0, 0))

	return anim


func _add_camera_key(anim: Animation, cam_track: int, zoom_track: int, at: float, position: Vector2, zoom: Vector2) -> void:
	anim.track_insert_key(cam_track, maxf(0.0, at), position)
	anim.track_insert_key(zoom_track, maxf(0.0, at), zoom)


# --- Cue handling -------------------------------------------------------

func _on_cue(kind: String, cue_id: String) -> void:
	cue_fired.emit(kind, cue_id)
	match kind:
		CinematicScript.KIND_PHASE:
			_on_phase_cue(cue_id)
		CinematicScript.KIND_SUBTITLE:
			_set_subtitle(cue_id)
		CinematicScript.KIND_SFX:
			audio.play_sfx(cue_id)
		CinematicScript.KIND_MUSIC:
			audio.play_bgm(cue_id)
		CinematicScript.KIND_AMBIENCE:
			audio.play_ambience(cue_id)
		CinematicScript.KIND_FLAG:
			_mark_story_once()


func _on_phase_cue(name: String) -> void:
	var index := CinematicScript.PHASE_NAMES.find(name)
	if index < 0:
		return
	if index == Phase.INSERT:
		shot_changed.emit(0)
	_phase_set(index)
	if index == Phase.RETURN:
		skip_button.visible = true


func _set_subtitle(text: String) -> void:
	subtitle.text = text
	subtitle.visible = text != ""


func _phase_set(value: int) -> void:
	phase = value
	phase_changed.emit(phase)


func _phase_name(value: int) -> String:
	if _rust != null:
		return str(_rust.call("phase_name", value))
	return _gd_phase_name(value)


func _gd_phase_name(value: int) -> String:
	if value >= 0 and value < CinematicScript.PHASE_NAMES.size():
		return CinematicScript.PHASE_NAMES[value]
	return "none"


# --- Finish -------------------------------------------------------------

func _mark_story_once() -> bool:
	if _marked:
		return _first_time
	_marked = true
	if script_data == null or ledger == null:
		return false
	_first_time = ledger.mark_once(script_data.completion_flag, script_data.quest_id)
	story_flag_set.emit(script_data.completion_flag, _first_time)
	return _first_time


func _on_animation_finished(anim_name: StringName) -> void:
	if String(anim_name) != ANIMATION_NAME:
		return
	_mark_story_once()
	_finish(false)


func _restore_camera_instant() -> void:
	camera_position = _base_camera
	camera_zoom = Vector2.ONE
	shot_index = -1


func _finish(did_skip: bool) -> void:
	if phase == Phase.DONE:
		return
	phase = Phase.DONE
	animation_player.stop()
	audio.stop_ambience()
	audio.restore_previous_bgm()
	visible = false
	ui_layer.visible = false
	skip_button.visible = false
	if pause_tree:
		get_tree().paused = _previous_paused
	if is_instance_valid(_previous_focus):
		_previous_focus.grab_focus()
	phase_changed.emit(phase)
	finished.emit(did_skip, _first_time)
