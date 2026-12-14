extends Node
## M8 battle background capture harness (development QA tool, not a game scene).
##
##   godot --path . res://tests/benchmark/M8BattleBackgroundCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_m8_bg \
##       --regions=0,1,2,3,4,5,6,7 --kinds=0,4 --window=1280x720 [--no-attack]
##
## Optional QA-only overrides (never read by production code):
##   --plate=<region>=<png path>   swap a region preset's plate in memory
##   --bg-filter=nearest|linear    force the background layer filter for an A/B
##   --tag=<label>                prefix saved shot names
##
## Mounts the real BattleScene with Battle V2, binds one encounter per region
## and kind, captures the battlefield and one real attack camera frame, and
## prints the resolved background/profile/actor metrics so grounding claims
## come from measurements, not impressions. It never writes saves and never
## touches production resources (in-memory preset overrides only).

const BATTLE := preload("res://scenes/battle/BattleScene.tscn")

var _shot_dir := ""
var _tag := ""
var _regions: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
var _kinds: Array[int] = [0, 4]
var _window := Vector2i.ZERO
var _plate_overrides: Dictionary = {}
var _force_filter := -1
var _attack := true
## No rendering required: bind each encounter and print resolved metrics only.
var _resolve_only := false


func _ready() -> void:
	_parse_args()
	if _shot_dir.is_empty() and not _resolve_only:
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	if DisplayServer.get_name() == "headless" and not _resolve_only:
		push_error("M8BattleBackgroundCapture needs a rendering display.")
		get_tree().quit(2)
		return
	if _window != Vector2i.ZERO:
		get_window().size = _window
	ProjectSettings.set_setting(BattleScene.V2_SETTING, true)
	await get_tree().process_frame
	for region in _regions:
		for kind in _kinds:
			await _capture_battle(region, kind)
	print("M8 BATTLE BACKGROUND CAPTURE DONE: ", _shot_dir)
	get_tree().quit(0)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			_shot_dir = arg.trim_prefix("--shot-dir=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--regions="):
			_regions.clear()
			for part in arg.trim_prefix("--regions=").split(","):
				_regions.append(int(part))
		elif arg.begins_with("--kinds="):
			_kinds.clear()
			for part in arg.trim_prefix("--kinds=").split(","):
				_kinds.append(int(part))
		elif arg.begins_with("--window="):
			var parts := arg.trim_prefix("--window=").split("x")
			if parts.size() == 2:
				_window = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--plate="):
			var spec := arg.trim_prefix("--plate=")
			var eq := spec.find("=")
			if eq > 0:
				_plate_overrides[int(spec.substr(0, eq))] = spec.substr(eq + 1)
		elif arg.begins_with("--bg-filter="):
			_force_filter = TextureRect.TEXTURE_FILTER_NEAREST if arg.trim_prefix("--bg-filter=") == "nearest" else TextureRect.TEXTURE_FILTER_LINEAR
		elif arg == "--no-attack":
			_attack = false
		elif arg == "--resolve-only":
			_resolve_only = true


func _capture_battle(region: int, kind: int) -> void:
	var battle := BATTLE.instantiate() as BattleScene
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	battle.arena.region_index = region
	battle.start_encounter(kind, 120, 120)
	_apply_overrides(battle, region)
	_advance_to_menu(battle)
	await get_tree().create_timer(0.45).timeout
	_print_metrics(battle, region, kind)
	var key := "r%d-k%d" % [region, kind]
	await _capture(key + "-idle")
	if not _attack or kind != _kinds[0]:
		battle.queue_free()
		await get_tree().process_frame
		return
	# One real basic attack through the shared command funnel (the V2 buttons
	# emit command_requested into activate_command), captured in the attack
	# camera frame so an edge reveal or overscan gap would be visible.
	battle.activate_command("quick")
	for tick in 40:
		if battle.state.phase == CombatTypes.Phase.PLAYER_ANIM:
			break
		battle.controller.tick(0)
	await get_tree().create_timer(0.14).timeout
	await _capture(key + "-attack")
	battle.queue_free()
	await get_tree().process_frame


func _apply_overrides(battle: BattleScene, region: int) -> void:
	var bg := battle.arena.get_node_or_null("BattleBackground") as BattleBackground
	if bg == null:
		return
	for preset in bg.presets:
		if preset == null or preset.region_index != region:
			continue
		var changed := false
		if _plate_overrides.has(region):
			var texture := _load_texture(String(_plate_overrides[region]))
			if texture != null:
				preset.landscape_plate = texture
				preset.landscape_plate_enabled = true
				preset.set("landscape_plate_development_only", false)
				changed = true
				print("M8 OVERRIDE region=%d plate=%s" % [region, _plate_overrides[region]])
		# configure() already ran inside start_encounter(); re-run it so the
		# swap actually reaches the Far layer.
		if changed:
			bg.configure(region)
		if _force_filter >= 0:
			var far := bg.get_node_or_null("Far") as TextureRect
			if far != null:
				far.texture_filter = _force_filter as CanvasItem.TextureFilter
				print("M8 OVERRIDE region=%d filter=%d" % [region, _force_filter])


func _load_texture(path: String) -> Texture2D:
	if path.begins_with("res://") or path.begins_with("user://"):
		return load(path) as Texture2D
	# QA-only: an absolute path outside the project (a delivered candidate that
	# is not staged yet) loads through Image, not ResourceLoader.
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		push_error("Could not load texture: " + path)
		return null
	return ImageTexture.create_from_image(image)


func _advance_to_menu(battle: BattleScene) -> void:
	var state := battle.controller.state as BattleState
	for tick in 200:
		if state.phase == CombatTypes.Phase.MENU:
			return
		battle.controller.tick(0)


func _push_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = pressed
	get_viewport().push_input(event)


func _print_metrics(battle: BattleScene, region: int, kind: int) -> void:
	var arena := battle.arena
	var bg := arena.get_node_or_null("BattleBackground") as BattleBackground
	print("M8 region=%d kind=%d window=%s arena=%s" % [region, kind, str(get_window().size), str(arena.size)])
	if bg != null:
		var far := bg.get_node_or_null("Far") as TextureRect
		var preset := bg._preset_for(region) if bg.has_method("_preset_for") else null
		var tex_path := far.texture.resource_path if far != null and far.texture != null else "<none>"
		var tex_size := far.texture.get_size() if far != null and far.texture != null else Vector2.ZERO
		var rect := far.get_global_rect() if far != null else Rect2()
		print("  bg registered_landscape=%s far_tex=%s size=%s filter=%d rect=%s" % [
			str(bg.registered_landscape), tex_path, str(tex_size),
			far.texture_filter if far != null else -1, str(rect)])
		if preset != null:
			print("  preset plate=%s enabled=%s dev_only=%s crop_y=%.2f" % [
				preset.landscape_plate.resource_path if preset.landscape_plate != null else "<none>",
				str(preset.landscape_plate_enabled), str(preset.get("landscape_plate_development_only")),
				preset.landscape_crop_y])
		else:
			print("  preset=<none> (legacy backdrop)")
		if tex_size.x > 0 and tex_size.y > 0 and rect.size.x > 0:
			var cover := maxf(rect.size.x / tex_size.x, rect.size.y / tex_size.y)
			var stretch := get_window().size.x / maxf(arena.size.x, 1.0)
			print("  cover_scale=%.4f canvas_stretch=%.4f effective=%.4f" % [cover, stretch, cover * stretch])
	var profile := arena.profile
	if profile != null:
		print("  profile=%s region_index=%d ground_horizon=%.3f ground_depth=%s party_anchor=%s enemy_anchor=%s" % [
			profile.region_name, profile.region_index, profile.ground_horizon,
			str(profile.ground_depth), str(profile.party_anchor), str(profile.enemy_anchor)])
	for i in 4:
		var point := arena.ally_marker(i)
		var height := arena.hero_height_at(i)
		var bounds := arena.hero_visual_bounds(i)
		print("  hero%d feet=%s norm=(%.4f, %.4f) height=%.1f bounds=%s" % [
			i, str(point), point.x / maxf(arena.size.x, 1.0), point.y / maxf(arena.size.y, 1.0), height, str(bounds)])
	var enemy := arena.enemy_center()
	var enemy_height := arena.enemy_height()
	print("  enemy feet=%s norm=(%.4f, %.4f) height=%.1f bounds=%s" % [
		str(enemy), enemy.x / maxf(arena.size.x, 1.0), enemy.y / maxf(arena.size.y, 1.0), enemy_height,
		str(arena.enemy_visual_bounds())])


func _capture(name: String) -> void:
	if _resolve_only or _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + name)
		return
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var file := (_tag + "-" if not _tag.is_empty() else "") + name + ".png"
	var err := image.save_png(_shot_dir.path_join(file))
	print("CAPTURE ", file, " ", str(image.get_size()), " -> ", error_string(err))
