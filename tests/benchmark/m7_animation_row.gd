extends Control
## One M7 candidate animation row: approved battle idle beside the delivered
## candidate strip, both on real BattleActorSlot instances at gameplay scale.
##
## The row mirrors what BattleArena does at runtime: it plays the authored
## Motion one-shot, assigns the candidate SpriteFrames animation and returns to
## battle_idle when it ends - except defeat, which holds its final pose.
## It is a development preview, never part of the production battle.
##
## Port ke Rust (gdext): VvM7AnimationRow memegang format teks, durasi frame
## dan manifest; Control ini tetap memegang slot aktor, await dan penyimpanan
## PNG. Bila ekstensi tidak dimuat, metode jatuh ke implementasi GDScript
## asli (_gd).

signal cycle_finished

## Existing (unrevised) states inspected for weapon disappearance on
## transitions away from the armed idle. The row's own action is skipped.
const TRANSITION_STATES := [&"guard", &"hit", &"victory", &"defeat", &"cast", &"attack"]
const RustBridge = preload("res://core/rust_bridge.gd")

@export var character_name := "Vektor"
@export var animation_name: StringName = &"attack"
@export var idle_frames: SpriteFrames
@export var candidate_frames: SpriteFrames
@export var fps := 10.0
## Defeat holds the last frame; attack and cast return to battle_idle.
@export var hold_final := false
## Battle display height at 1280x720: BattlefieldProfile.hero_height (0.219)
## times 720. Both slots use it so the comparison is at actual gameplay size.
@export var display_height := 157.68

var _idle: BattleActorSlot
var _candidate: BattleActorSlot
var _name_label: Label
var _meta_label: Label
var _state_label: Label
var _cycle_running := false
var _capturing := false
var _started_ms := 0
var _last_frame := -1
var _frame_ms: Array[int] = [0, 0, 0, 0]
var _burst: Array[Image] = [null, null, null, null]


func _ready() -> void:
	_idle = get_node("Panel/Margin/Content/IdleStage/IdleSlot/IdleActor") as BattleActorSlot
	_candidate = get_node("Panel/Margin/Content/CandidateStage/CandidateSlot/CandidateActor") as BattleActorSlot
	_name_label = get_node("Panel/Margin/Content/Info/Name") as Label
	_meta_label = get_node("Panel/Margin/Content/Info/Meta") as Label
	_state_label = get_node("Panel/Margin/Content/Info/State") as Label
	(get_node("Panel/Margin/Content/Info/Replay") as Button).pressed.connect(play_cycle)
	if idle_frames != null:
		_idle.set_frames(idle_frames, &"battle_idle")
		_idle.fit_frames(display_height)
	if candidate_frames != null:
		_candidate.set_frames(candidate_frames, &"battle_idle")
		_candidate.fit_frames(display_height)
	_candidate.frames_finished.connect(_on_candidate_finished)
	_name_label.text = "%s - %s" % [character_name, animation_name]
	var count := candidate_frames.get_frame_count(animation_name) if candidate_frames != null else 0
	_meta_label.text = _meta_text(count, fps, display_height)
	_state_label.text = "idle"
	set_process(false)


func capture_prefix() -> String:
	if ClassDB.class_exists("VvM7AnimationRow"):
		return ClassDB.class_call_static("VvM7AnimationRow", "capture_prefix", character_name, String(animation_name))
	return _gd_capture_prefix()


func play_cycle() -> void:
	if _cycle_running or candidate_frames == null or not candidate_frames.has_animation(animation_name):
		return
	_cycle_running = true
	_state_label.text = "idle"
	_candidate.set_frames(candidate_frames, &"battle_idle")
	_candidate.fit_frames(display_height)
	await get_tree().create_timer(0.7).timeout
	if not is_inside_tree():
		return
	_burst = [null, null, null, null]
	_frame_ms = [0, 0, 0, 0]
	_last_frame = -1
	_started_ms = Time.get_ticks_msec()
	_capturing = true
	set_process(true)
	# Same two calls as BattleArena._play_hero: the authored Motion one-shot
	# plus the SpriteFrames animation.
	_candidate.play_once(animation_name)
	_candidate.set_frames(candidate_frames, animation_name)
	_candidate.fit_frames(display_height)


func _process(_delta: float) -> void:
	if not _capturing:
		return
	var frames := _candidate.frames()
	if frames == null:
		return
	var index := frames.frame
	if index == _last_frame:
		return
	_last_frame = index
	if index >= 0 and index < _frame_ms.size():
		_frame_ms[index] = Time.get_ticks_msec() - _started_ms
		_state_label.text = "frame %d/%d" % [index + 1, _frame_ms.size()]
	_capture_frame(index)


## Reads the rendered frame only after it was drawn, so each stored image is
## the frame the animation actually showed (not the previous one).
func _capture_frame(index: int) -> void:
	await RenderingServer.frame_post_draw
	if index >= 0 and index < _burst.size():
		_burst[index] = get_viewport().get_texture().get_image()


func _on_candidate_finished(animation: StringName) -> void:
	if not _capturing or animation != animation_name:
		return
	_capturing = false
	set_process(false)
	if hold_final:
		_state_label.text = "held final pose"
	else:
		_state_label.text = "return to idle"
		await get_tree().create_timer(0.45).timeout
		if is_inside_tree():
			_candidate.set_frames(candidate_frames, &"battle_idle")
			_candidate.fit_frames(display_height)
	_cycle_running = false
	cycle_finished.emit()


## QA capture: idle, the four really rendered candidate frames, then the
## held defeat pose or the returned idle. Full-viewport PNGs plus a JSON
## manifest (crop rect, measured frame times) for the motion recordings.
func capture_to(dir: String, prefix: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _settle()
	await _save_shot(dir.path_join(prefix + "-01-idle.png"))
	play_cycle()
	await cycle_finished
	for index in _burst.size():
		if _burst[index] != null:
			_burst[index].save_png(dir.path_join("%s-02-candidate-f%d.png" % [prefix, index]))
	await _settle()
	await _save_shot(dir.path_join(prefix + ("-03-held-final.png" if hold_final else "-03-return-idle.png")))
	_write_manifest(dir, prefix)
	print("M7 PREVIEW %s: frame_ms=%s" % [prefix, str(_frame_ms)])


## Captures one settled frame of every existing state that was not revised in
## this delivery, so a weapon that disappears on the transition is visible
## instead of concealed. Returns to the armed idle once at the end.
func capture_transitions_to(dir: String, prefix: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var captured: Array[String] = []
	for state: StringName in TRANSITION_STATES:
		if state == animation_name or candidate_frames == null or not candidate_frames.has_animation(state):
			continue
		_candidate.set_frames(candidate_frames, state)
		_candidate.fit_frames(display_height)
		await get_tree().create_timer(0.28).timeout
		await _save_shot(dir.path_join("%s-04-state-%s.png" % [prefix, state]))
		captured.append(String(state))
	_candidate.set_frames(candidate_frames, &"battle_idle")
	_candidate.fit_frames(display_height)
	await get_tree().create_timer(0.2).timeout
	await _save_shot(dir.path_join(prefix + "-04-back-to-armed-idle.png"))
	print("M7 PREVIEW %s: transition states captured=%s" % [prefix, str(captured)])


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " -> ", error_string(err))


func _write_manifest(dir: String, prefix: String) -> void:
	var stage := get_node("Panel/Margin/Content/CandidateStage") as Control
	var rect := stage.get_global_rect()
	var idle_stage := get_node("Panel/Margin/Content/IdleStage") as Control
	var idle_rect := idle_stage.get_global_rect()
	var data := _manifest(rect, idle_rect)
	var file := FileAccess.open(dir.path_join(prefix + "-meta.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))


## --- Shim Rust (gdext) + implementasi GDScript asli ---


func _meta_text(frame_count: int, p_fps: float, p_display_height: float) -> String:
	if ClassDB.class_exists("VvM7AnimationRow"):
		return ClassDB.class_call_static("VvM7AnimationRow", "meta_text", frame_count, p_fps, p_display_height)
	return _gd_meta_text(frame_count, p_fps, p_display_height)


func _manifest(rect: Rect2, idle_rect: Rect2) -> Dictionary:
	if ClassDB.class_exists("VvM7AnimationRow"):
		return ClassDB.class_call_static("VvM7AnimationRow", "manifest", character_name, String(animation_name), fps, hold_final, display_height, rect, idle_rect, RustBridge.plain(_frame_ms))
	return _gd_manifest(rect, idle_rect)


func _gd_meta_text(frame_count: int, p_fps: float, p_display_height: float) -> String:
	return "%d frame @ %.0f fps - non-loop\nanchor 64,120 - cell 128x128\nmotion: arena lunge + idle bob\ndisplay height %.1f px" % [
		frame_count, p_fps, p_display_height]


func _gd_manifest(rect: Rect2, idle_rect: Rect2) -> Dictionary:
	var durations: Array[int] = []
	for index in _frame_ms.size():
		var next: int = _frame_ms[index + 1] if index + 1 < _frame_ms.size() else 0
		durations.append(maxi(0, next - _frame_ms[index]))
	return {
		"character": character_name,
		"animation": String(animation_name),
		"fps": fps,
		"hold_final": hold_final,
		"display_height": display_height,
		"anchor": [64, 120],
		"crop": [int(rect.position.x), int(rect.position.y), int(rect.size.x), int(rect.size.y)],
		"idle_crop": [int(idle_rect.position.x), int(idle_rect.position.y), int(idle_rect.size.x), int(idle_rect.size.y)],
		"ground_y": int(rect.position.y + 220.0),
		"frame_ms": _frame_ms,
		"frame_durations_ms": durations,
	}


func _gd_capture_prefix() -> String:
	return "%s-%s" % [character_name.to_lower(), String(animation_name)]
