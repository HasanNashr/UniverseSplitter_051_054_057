extends SceneTree
## Author the "Kristal di Timur" timeline into its scene.
##
## CinematicPlayer builds the AnimationPlayer timeline from CinematicScript
## when the scene has none. This tool writes that timeline into
## KristalTimur.tscn so it can be inspected and edited in Godot's Animation
## panel; the runtime then plays the authored one.
##
## Run from the repo root:
##   godot --headless --path . -s tools/bake_cinematic_timeline.gd
##   godot --headless --path . -s tools/bake_cinematic_timeline.gd -- --force
##
## Without --force an authored timeline is left alone: generation never
## overwrites edits made in the editor. Re-run with --force after changing the
## script data (dialogues/quests/timing), which intentionally discards edits.
##
## Port ke Rust (gdext): VvBakeCinematicTimeline memegang logika murni (parse
## argumen dan keputusan skip). Skrip ini tetap memuat scene, membangun
## timeline Animation dan menyimpan PackedScene. Tanpa ekstensi, fungsi jatuh
## ke implementasi GDScript asli (_gd_).

const SCENE_PATH := "res://scenes/cinematics/KristalTimur.tscn"
const EastCrystal = preload("res://scripts/cinematics/east_crystal_script.gd")
const CinematicPlayerScript = preload("res://scripts/cinematics/cinematic_player.gd")


func _init() -> void:
	var force := _force_requested(OS.get_cmdline_user_args())
	var packed := load(SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Scene tidak bisa dibaca: " + SCENE_PATH)
		quit(1)
		return
	var scene := packed.instantiate()
	var player := scene as CinematicPlayer
	var anim_player := scene.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player == null or anim_player == null:
		push_error("KristalTimur.tscn tidak punya CinematicPlayer/AnimationPlayer")
		scene.free()
		quit(1)
		return
	var animation_name: StringName = CinematicPlayerScript.ANIMATION_NAME
	var library: AnimationLibrary
	if anim_player.has_animation_library(""):
		library = anim_player.get_animation_library("")
	else:
		library = AnimationLibrary.new()
		anim_player.add_animation_library("", library)
	if _should_skip(library.has_animation(animation_name), force):
		print("SKIP %s: timeline sudah ada (pakai --force untuk menimpa)" % SCENE_PATH)
		scene.free()
		quit(0)
		return
	player.script_data = EastCrystal.build()
	var timeline := player.build_timeline()
	if library.has_animation(animation_name):
		library.remove_animation(animation_name)
	library.add_animation(animation_name, timeline)
	var out := PackedScene.new()
	var err := out.pack(scene)
	scene.free()
	if err != OK:
		push_error("Gagal pack scene (error %d)" % err)
		quit(1)
		return
	err = ResourceSaver.save(out, SCENE_PATH)
	if err != OK:
		push_error("Gagal menyimpan scene (error %d)" % err)
		quit(1)
		return
	print("CINEMATIC TIMELINE BAKE: %s (%d track, %.2f dtk)" % [SCENE_PATH, timeline.get_track_count(), timeline.length])
	quit(0)


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _force_requested(args: PackedStringArray) -> bool:
	if ClassDB.class_exists("VvBakeCinematicTimeline"):
		return ClassDB.class_call_static("VvBakeCinematicTimeline", "force_requested", args)
	return _gd_force_requested(args)


func _should_skip(has_animation: bool, force: bool) -> bool:
	if ClassDB.class_exists("VvBakeCinematicTimeline"):
		return ClassDB.class_call_static("VvBakeCinematicTimeline", "should_skip", has_animation, force)
	return _gd_should_skip(has_animation, force)


func _gd_force_requested(args: PackedStringArray) -> bool:
	return args.has("--force")


func _gd_should_skip(has_animation: bool, force: bool) -> bool:
	return has_animation and not force
