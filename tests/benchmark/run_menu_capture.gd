extends Node
## Capture the Vector Flow menu pages for visual QA (not a game scene).
##
##   godot --path . res://tests/benchmark/MenuCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/vv_menu_shots --page=party
##
## Opens the real MenuHub scene, goes to one page and, for the party page,
## cycles every member so the character-switch animation can be compared.
## Windowed run: headless has no rendering.

const MENU_HUB := preload("res://scenes/boot/MenuHub.tscn")

var shot_dir := ""
var page := "party"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-dir="):
			shot_dir = arg.substr("--shot-dir=".length())
		elif arg.begins_with("--page="):
			page = arg.substr("--page=".length())
	if shot_dir == "":
		push_error("Butuh --shot-dir=<path>")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	var menu := MENU_HUB.instantiate()
	add_child(menu)
	await get_tree().process_frame
	# The menu is a pause menu (PROCESS_MODE_WHEN_PAUSED); mirror the game so
	# its tweens and animations run exactly as in play.
	get_tree().paused = true
	menu.open()
	await get_tree().create_timer(0.6).timeout
	if page == "hub":
		await _shot("hub")
		get_tree().quit(0)
		return
	menu.goto_page(page)
	await get_tree().create_timer(0.6).timeout
	var vf := VfData.shared()
	for i in range(vf.ally_count()):
		vf.select_ally(i)
		if i == 1:
			# Frame sequence of the diagonal switch wipe (0.22 s), captured
			# right after the selection changes.
			for step in 3:
				await get_tree().create_timer(0.07).timeout
				await _shot("switch_frame_%d" % step)
		await get_tree().create_timer(0.5).timeout
		await _shot("%s_%d_%s" % [page, i, vf.ally_name(i).to_lower()])
	get_tree().quit(0)


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var art := get_tree().root.find_child("Art", true, false) as TextureRect
	if art == null:
		for node in get_tree().root.find_children("*", "TextureRect", true, false):
			if str(node.name).begins_with("Art") and node.get_parent() != null and str(node.get_parent().name) == "CharacterStage":
				var m := node.material as ShaderMaterial
				print("STAGE ART: tex=%s rect=%s size=%s vis=%s progress=%s" % [
					node.texture.resource_path if node.texture != null else "null",
					str(node.get_global_rect()), str(node.size), str(node.visible),
					str(m.get_shader_parameter("progress")) if m != null else "no-material"])
	if art != null:
		var mat := art.material as ShaderMaterial
		print("Art: tex=%s size=%s visible=%s progress=%s" % [
			art.texture.resource_path if art.texture != null else "null",
			str(art.size), str(art.visible),
			str(mat.get_shader_parameter("progress")) if mat != null else "no-material"])
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(key + ".png"))
	print("SHOT ", key)
