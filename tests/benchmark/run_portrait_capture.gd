extends Node
## Capture the real Vector Flow party page for portrait review (dev QA only).
##
##   godot --path . res://tests/benchmark/PortraitCapture.tscn -- \
##       --shot-dir=E:/Hermes/cache/scratch/portrait_ui/svg
##
## Opens the actual menu scene, goes to the party page, captures the default
## member and Sari (index 3), then quits. Runs windowed: headless has no
## rendering.

const MENU := "res://scenes/ui/VectorFlowMenu.tscn"
const VfData := preload("res://scripts/ui/vf_data.gd")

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
	var menu := (load(MENU) as PackedScene).instantiate()
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	menu.open()
	await get_tree().create_timer(0.5).timeout
	menu.goto_page(page)
	await get_tree().create_timer(0.8).timeout
	if page != "party":
		await _shot(page)
		get_tree().quit(0)
		return
	await _shot("party_default")
	VfData.shared().select_ally(3)
	print("PORTRAIT PATH: ", VfData.shared().portrait_path(3))
	var page: Variant = menu.get("_pages").get("party")
	var portrait_node: TextureRect = page.get("_portrait")
	if portrait_node != null and portrait_node.texture != null:
		print("PORTRAIT NODE TEX: ", portrait_node.texture.resource_path, " ", portrait_node.texture.get_size(), " rect=", portrait_node.get_global_rect())
	await get_tree().create_timer(0.8).timeout
	await _shot("party_sari")
	get_tree().quit(0)


func _shot(key: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Screenshot kosong: " + key)
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	image.save_png(shot_dir.path_join(key + ".png"))
	print("SHOT ", key)
