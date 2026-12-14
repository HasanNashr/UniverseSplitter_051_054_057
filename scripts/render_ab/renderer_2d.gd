extends Node2D
## Renderer A - layered 2D.
## Terrain + water + y-sorted props/actors + foreground canopy + local sprite
## lighting + contact shadows, framed by a Camera2D. Reads ABWorldSim only.
##
## Port ke Rust (gdext): VvRenderer2D memegang matematika murni (pemisahan
## layer air/tanah, anchor kaki aktor, fade kanopi, pusat portal); node dan
## material tetap di sini. Bila ekstensi tidak dimuat, fungsi jatuh ke
## implementasi GDScript asli (_gd).

const ABArt = preload("res://scripts/render_ab/ab_art.gd")
const TILE := 16

const HOUSE_SPOTS: Array[Vector2i] = [
	Vector2i(5, 11), Vector2i(4, 20), Vector2i(6, 34), Vector2i(46, 33), Vector2i(13, 5),
]
const CANOPY_SPOTS: Array[Vector2] = [
	Vector2(170, 180), Vector2(180, 300), Vector2(168, 420), Vector2(176, 540), Vector2(180, 660),
	Vector2(90, 240), Vector2(260, 500),
	Vector2(110, 120), Vector2(120, 200), Vector2(120, 300), Vector2(240, 300), Vector2(330, 310),
	Vector2(440, 320), Vector2(560, 330), Vector2(650, 320), Vector2(680, 240), Vector2(640, 160),
	Vector2(520, 140), Vector2(400, 140), Vector2(280, 120), Vector2(160, 120), Vector2(110, 60),
]

const WATER_SHADER := """
shader_type canvas_item;
uniform float wave_speed = 2.2;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float wave = sin(TIME * wave_speed + FRAGCOORD.x * 0.09 + FRAGCOORD.y * 0.13);
	c.rgb = mix(c.rgb, vec3(0.42, 0.72, 0.90), 0.16 + 0.10 * wave);
	COLOR = c;
}
"""

var sim: RefCounted
var ground: TileMapLayer
var water: TileMapLayer
var props: Node2D
var actors: Node2D
var foreground: Node2D
var camera: Camera2D
var player_sprite: Sprite2D
var player_shadow: Sprite2D
var crystal_node: Node2D
var portal_nodes: Array[Node2D] = []
var canopy_sprites: Array[Sprite2D] = []
var actor_nodes: Dictionary = {}
var chest_nodes: Dictionary = {}
var gate_nodes: Dictionary = {}
var built_map := -1


func build(sim_ref: RefCounted) -> void:
	sim = sim_ref
	name = "Renderer2D"
	_build_layers()
	_rebuild_map()
	_build_player()
	_build_camera()


func _build_layers() -> void:
	ground = TileMapLayer.new()
	ground.name = "Terrain"
	ground.z_index = 0
	add_child(ground)

	water = TileMapLayer.new()
	water.name = "Water"
	water.z_index = 1
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	mat.shader = sh
	water.material = mat
	add_child(water)

	props = Node2D.new()
	props.name = "PropsYSort"
	props.y_sort_enabled = true
	props.z_index = 2
	add_child(props)

	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	actors.z_index = 3
	add_child(actors)

	foreground = Node2D.new()
	foreground.name = "Foreground"
	foreground.z_index = 10
	add_child(foreground)


func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = ABArt.tile_atlas()
	src.texture_region_size = Vector2i(TILE, TILE)
	for i in range(ABArt.ATLAS_COLS):
		src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)
	return ts


func _rebuild_map() -> void:
	built_map = sim.map_index
	var ts := _make_tileset()
	ground.tile_set = ts
	water.tile_set = ts
	ground.clear()
	water.clear()
	for child in props.get_children():
		child.queue_free()
	for child in foreground.get_children():
		foreground.remove_child(child)
		child.queue_free()
	canopy_sprites.clear()
	portal_nodes.clear()
	crystal_node = null

	var d: Dictionary = sim.map_def()
	var w := int(d["w"])
	var h := int(d["h"])
	var tiles: Array = d["tiles"]
	for ty in range(h):
		for tx in range(w):
			var id := int(tiles[ty * w + tx])
			if _tile_layer(id) == 1:
				water.set_cell(Vector2i(tx, ty), 0, Vector2i(ABArt.TILE_COUNT, 0))
			else:
				ground.set_cell(Vector2i(tx, ty), 0, Vector2i(id, 0))

	# Props: village houses on solid clusters (visual only, y-sorted).
	if sim.map_index == 0:
		for spot in HOUSE_SPOTS:
			var hs := Sprite2D.new()
			hs.texture = ABArt.house_texture()
			hs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			hs.position = Vector2(spot.x * TILE + 8, spot.y * TILE + 24)
			props.add_child(hs)

	# Portals.
	for p in sim.portals_on_map():
		var r: Array = p["rect"]
		var pn := Node2D.new()
		pn.position = _portal_center(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
		var spr := Sprite2D.new()
		spr.texture = ABArt.portal_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -16)
		pn.add_child(spr)
		var glow := Sprite2D.new()
		glow.texture = ABArt.light_gradient()
		glow.centered = true
		glow.modulate = Color(0.2, 0.9, 0.8, 0.25)
		glow.scale = Vector2(0.7, 0.7)
		pn.add_child(glow)
		props.add_child(pn)
		portal_nodes.append(pn)

	# Crystal landmark + local sprite light.
	for lm in sim.landmarks_on_map():
		if str(lm["kind"]) != "crystal":
			continue
		var c := Node2D.new()
		c.position = lm["center"] + Vector2(0, 8)
		var cs := Sprite2D.new()
		cs.texture = ABArt.crystal_texture()
		cs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cs.centered = true
		cs.offset = Vector2(0, -12)
		c.add_child(cs)
		var glow := Sprite2D.new()
		glow.texture = ABArt.light_gradient()
		glow.centered = true
		glow.modulate = Color(0.35, 0.95, 0.9, 0.35)
		glow.scale = Vector2(1.1, 1.1)
		c.add_child(glow)
		var light := PointLight2D.new()
		light.texture = ABArt.light_gradient()
		light.color = Color(0.35, 0.95, 0.9)
		light.energy = 1.1
		light.texture_scale = 1.4
		light.position = Vector2(0, -12)
		c.add_child(light)
		props.add_child(c)
		crystal_node = c

	# Foreground canopy.
	for pos in CANOPY_SPOTS:
		var cs2 := Sprite2D.new()
		cs2.texture = ABArt.canopy_texture()
		cs2.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cs2.centered = true
		cs2.position = pos
		foreground.add_child(cs2)
		canopy_sprites.append(cs2)

	_rebuild_actors()
	_rebuild_chests()
	_rebuild_gates()


func _rebuild_actors() -> void:
	for child in actors.get_children():
		child.queue_free()
	actor_nodes.clear()
	for a in sim.actors_on_map():
		var node := Node2D.new()
		node.name = str(a["stable_id"]).replace(":", "_")
		var center: Vector2 = a["center"]
		node.position = _actor_anchor(center)
		var shadow := Sprite2D.new()
		shadow.texture = ABArt.shadow_texture()
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow.centered = true
		shadow.offset = Vector2(0, -1)
		node.add_child(shadow)
		var spr := Sprite2D.new()
		match str(a["sprite"]):
			"npc":
				spr.texture = ABArt.npc_texture(int(a["variant"]))
			"enemy":
				spr.texture = ABArt.enemy_texture()
			_:
				spr.texture = ABArt.trainer_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -8)
		node.add_child(spr)
		actors.add_child(node)
		actor_nodes[str(a["stable_id"])] = node


func _rebuild_chests() -> void:
	for child in chest_nodes.values():
		child.queue_free()
	chest_nodes.clear()
	for c in sim.chests_on_map():
		var node := Node2D.new()
		node.position = Vector2(c["center"].x, c["center"].y + 8)
		var spr := Sprite2D.new()
		spr.texture = ABArt.house_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -10)
		spr.scale = Vector2(0.35, 0.35)
		node.add_child(spr)
		var shadow := Sprite2D.new()
		shadow.texture = ABArt.shadow_texture()
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shadow.centered = true
		shadow.offset = Vector2(0, -1)
		node.add_child(shadow)
		props.add_child(node)
		chest_nodes[str(c["stable_id"])] = node
		node.visible = not bool(c["taken"])


func _rebuild_gates() -> void:
	for child in gate_nodes.values():
		child.queue_free()
	gate_nodes.clear()
	for g in sim.gates_on_map():
		var rect: Rect2 = g["rect"]
		var node := Node2D.new()
		node.position = rect.position + rect.size * 0.5
		var spr := Sprite2D.new()
		spr.texture = ABArt.gate_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		node.add_child(spr)
		props.add_child(node)
		gate_nodes[str(g["stable_id"])] = node
		node.visible = not bool(g["open"])


func _build_player() -> void:
	var node := Node2D.new()
	node.name = "Player"
	node.y_sort_enabled = false
	player_shadow = Sprite2D.new()
	player_shadow.texture = ABArt.shadow_texture()
	player_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_shadow.centered = true
	player_shadow.offset = Vector2(0, -1)
	node.add_child(player_shadow)
	player_sprite = Sprite2D.new()
	player_sprite.texture = ABArt.player_texture()
	player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_sprite.centered = true
	player_sprite.offset = Vector2(0, -8)
	node.add_child(player_sprite)
	actors.add_child(node)
	player_node = node


var player_node: Node2D


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.name = "Camera2D"
	camera.zoom = Vector2(2, 2)
	camera.enabled = true
	add_child(camera)


func sync(delta: float) -> void:
	if built_map != sim.map_index:
		_rebuild_map()
	var c: Vector2 = sim.center()
	if player_node != null:
		player_node.position = _player_anchor(c)
	if camera != null:
		camera.position = sim.camera_target().round()
	for cs in canopy_sprites:
		var near := _canopy_near(cs.position, c)
		var target_alpha := _canopy_target_alpha(near)
		cs.modulate.a = _fade_alpha(cs.modulate.a, target_alpha, delta)
	if crystal_node != null:
		crystal_node.get_child(0).position.y = -12.0 + sin(Time.get_ticks_msec() * 0.002) * 1.5
	for sid in chest_nodes.keys():
		var chest: Node2D = chest_nodes[sid]
		chest.visible = not sim.chest_taken.has(sid)
	for g in sim.gates_on_map():
		var gn: Node2D = gate_nodes.get(str(g["stable_id"]))
		if gn != null:
			gn.visible = not bool(g["open"])


func stats() -> Dictionary:
	return {
		"renderer": "A-layered-2d",
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"nodes": _count_nodes(self),
		"canopies": canopy_sprites.size(),
	}


func _count_nodes(n: Node) -> int:
	var total := 1
	for ch in n.get_children():
		total += _count_nodes(ch)
	return total


## --- Helper Rust (VvRenderer2D) dengan fallback GDScript ---


func _tile_layer(id: int) -> int:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "tile_layer", id)
	return _gd_tile_layer(id)


func _actor_anchor(center: Vector2) -> Vector2:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "actor_anchor", center)
	return _gd_actor_anchor(center)


func _player_anchor(center: Vector2) -> Vector2:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "player_anchor", center)
	return _gd_player_anchor(center)


func _canopy_near(target: Vector2, center: Vector2) -> bool:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "canopy_near", target, center)
	return _gd_canopy_near(target, center)


func _canopy_target_alpha(near: bool) -> float:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "canopy_target_alpha", near)
	return _gd_canopy_target_alpha(near)


func _fade_alpha(current: float, target: float, delta: float) -> float:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "fade_alpha", current, target, delta)
	return _gd_fade_alpha(current, target, delta)


func _portal_center(rect: Rect2) -> Vector2:
	if ClassDB.class_exists("VvRenderer2D"):
		return ClassDB.class_call_static("VvRenderer2D", "portal_center", rect)
	return _gd_portal_center(rect)


func _gd_tile_layer(id: int) -> int:
	return 1 if id == 6 else 0


func _gd_actor_anchor(center: Vector2) -> Vector2:
	return Vector2(center.x, center.y + 8)


func _gd_player_anchor(center: Vector2) -> Vector2:
	return Vector2(center.x, center.y + 8)


func _gd_canopy_near(target: Vector2, center: Vector2) -> bool:
	return absf(target.x - center.x) < 40.0 and absf(target.y - (center.y - 8)) < 32.0


func _gd_canopy_target_alpha(near: bool) -> float:
	return 0.30 if near else 1.0


func _gd_fade_alpha(current: float, target: float, delta: float) -> float:
	return lerpf(current, target, clampf(delta * 8.0, 0.0, 1.0))


func _gd_portal_center(rect: Rect2) -> Vector2:
	return rect.position + rect.size * 0.5
