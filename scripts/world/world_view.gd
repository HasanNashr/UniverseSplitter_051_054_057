extends Node2D
## Layered 2D world view (Phase 3 decision: Renderer A is the baseline).
##
## Layers, back to front: Terrain (TileMapLayer) -> Water (TileMapLayer) ->
## Props (y-sorted: portals, signs, chests, gates) -> Actors (y-sorted: player,
## NPCs, enemies, trainers) -> Foreground canopy with proximity fade, framed by
## a Camera2D that follows the legacy camera target. Lives inside a 240x160
## SubViewport, so world coordinates are exactly the legacy logical pixels.

const WorldArt = preload("res://scripts/world/world_art.gd")
const PlayerMover = preload("res://scripts/world/player_mover.gd")

const TILE := 16
const ART_SCALE := 2.0
const Visuals = preload("res://scripts/world/world_visuals.gd")
const CombatArt = preload("res://scripts/battle/combat_art.gd")
## Reversible M7.6/M7.7 field walk/run candidate (armed idle + dedicated run).
const FIELD_CANDIDATE_FRAMES := "res://resources/characters/candidates/pack_vektor_frames_candidate.tres"
## Saved TileSet for editing terrain in the Godot editor; world tests guard it
## against drift from the atlas and maps.json.
const TERRAIN_TILESET_PATH := "res://assets/world/terrain/terrain_tileset.tres"
## Editable HD-2D atmosphere layer (CanvasLayer + shader quad with exports).
const ATMOSPHERE_SCENE := "res://scenes/vfx/Atmosphere.tscn"
## Per-region tints and shader strengths, editable in the Inspector.
const ATMOSPHERE_PRESETS := preload("res://resources/world/atmosphere_presets.tres")
## Editable entity visuals. Each scene owns its Sprite2D/Glow/Shadow structure
## and exported defaults; the view instances them and only assigns textures.
const ENTITY_SCENES := {
	"portal": "res://scenes/world/entities/Portal.tscn",
	"sign": "res://scenes/world/entities/Sign.tscn",
	"chest": "res://scenes/world/entities/Chest.tscn",
	"gate": "res://scenes/world/entities/Gate.tscn",
	"plate": "res://scenes/world/entities/Plate.tscn",
	"crate": "res://scenes/world/entities/Crate.tscn",
	"actor": "res://scenes/world/entities/Actor.tscn",
	"npc": "res://scenes/world/entities/NpcActor.tscn",
	"enemy": "res://scenes/world/entities/EnemyActor.tscn",
	"trainer": "res://scenes/world/entities/TrainerActor.tscn",
	"player": "res://scenes/world/entities/PlayerActor.tscn",
}
# Landmark anchors chosen from actual solid cells. The footprints/collision are unchanged.
const LANDMARKS := {
	0: [[12,4,2,42], [13,10,2,40], [4,13,2,42]],
	1: [[10,3,0,42], [6,7,3,32]],
	2: [[3,9,4,32]],
	3: [[5,5,4,44]],
	4: [[4,10,3,44]],
	5: [[4,2,7,40], [4,9,7,44]],
	6: [[3,3,6,38], [11,3,2,42]],
	7: [[11,2,5,44], [3,3,6,36]],
}
const REGIONAL_COMPOSITION_SETTING := "vector_flow/use_regional_composition"
var _authored_scenery_clearance := Rect2i()
var _modern_terrain := false
var _scenery: Dictionary = {}
var _scenery_chunk := Vector2i(-9999, -9999)
var _last_player_pos := Vector2(-9999, -9999)
var _last_walk_frame := -1
var _scenery_near: Array[Node2D] = []
var _tileset_cache: TileSet
var _shadow_texture: Texture2D
var _glow_texture: Texture2D
var _entity_scenes: Dictionary = {}
var _atmosphere: ShaderMaterial
var _atmosphere_layer: CanvasLayer
var environment: RegionEnvironment
var _runtime_glows: Array[Vector2] = []
var _field_lighting: RegionEnvironmentProfile
var _session_motion := false
var _vfx: FieldVfx
var _vfx_last_center := Vector2.ZERO
var _dust_travel := 0.0
var _env_applied_map := -999
var _env_applied_view := Rect2()
var _env_applied_glows := -1

const CANOPY_SPOTS := {
	0: [Vector2(104, 136), Vector2(232, 104), Vector2(296, 168), Vector2(72, 232)],
	1: [Vector2(136, 56), Vector2(184, 88), Vector2(648, 328), Vector2(712, 328),
		Vector2(72, 136), Vector2(216, 152), Vector2(344, 200)],
}

var defs: RefCounted
var controller: Node
var state: RefCounted

var terrain: TileMapLayer
var water: TileMapLayer
var props: Node2D
var actors: Node2D
var foreground: Node2D
var camera: Camera2D
var exploration_camera_v2 := false
var _authored_visual: TileMapLayer
var player_node: Node2D
var player_sprite: Sprite2D
## SpriteFrames player visual (resources/characters/player_frames.tres); when
## the scene provides it the legacy Sprite2D path is skipped entirely.
var player_anim: AnimatedSprite2D

var built_map := -1
var cam_pos := Vector2.ZERO
var _player_facing := Vector2.ZERO
## Field animation state key: the pack actor advances its own frames, so the
## moving/sprinting pair decides when to switch idle/walk/run. `_move_hold`
## bridges render frames without a physics step so the state does not flicker.
var _last_moved := false
var _last_sprinting := false
var _move_hold := 0.0
var _portal_nodes: Array[Node2D] = []
var _canopy: Array[Sprite2D] = []
## Authored decor props (from the region scene) whose canopy must fade when
## the player walks behind them.
var _authored_canopy: Array[Node2D] = []
var _chest_nodes: Dictionary = {}
var _gate_nodes: Dictionary = {}
## Bab 4: whether the finished bridge planks are already painted on this map.
var _bridge_painted := false
var _enemy_nodes: Dictionary = {}
var _trainer_nodes: Dictionary = {}
var _npc_nodes: Dictionary = {}
var _crate_node: Node2D = null
## Tiles occupied by entities (plus one ring), so scenery never grows over an
## NPC, chest, portal or enemy.
var _entity_tiles: Dictionary = {}
## Sparse ground decoration (transparent flower decals).
var _decor: Dictionary = {}
var _flower_texture: Texture2D
var _time := 0.0

## Port ke Rust (gdext): VvWorldView memegang aturan murni tampilan (center
## entity, tile entity, metrik fit sprite, nama/kecepatan animasi pack, target
## kamera, skala dekor). Layer, streaming dan node tetap di sini; tanpa
## ekstensi metode jatuh ke implementasi GDScript asli (_gd).
var _rust: Object = null


func _ensure_rust() -> void:
	if _rust != null:
		return
	if ClassDB.class_exists("VvWorldView"):
		_rust = ClassDB.class_call_static("VvWorldView", "create")


func build(p_defs: RefCounted, p_controller: Node) -> void:
	defs = p_defs
	controller = p_controller
	state = p_controller.state
	name = "WorldView"
	_shadow_texture = WorldArt.shadow_texture()
	_glow_texture = WorldArt.light_gradient()
	_bind_layers()
	_bind_atmosphere()
	_bind_environment()
	_bind_field_vfx()
	_bind_camera()
	_bind_player()
	_ensure_layer_order()
	_rebuild_map()
	if exploration_camera_v2 and camera.has_method("follow_exploration"):
		_sync_camera(controller.player_center(), 0.0, true)
	else:
		cam_pos = PlayerMover.camera_target(controller.player_center(), Vector2(defs.map_pixel_size(state.map_index)))
		camera.position = (cam_pos + PlayerMover.CAM_VIEW * 0.5).round()


## Editable scene parts are bound when present; a bare WorldView.new()
## (tests, tools) still builds the same tree in code.
func _part(parent: Node, part_name: String, fallback: Node) -> Node:
	var node := parent.get_node_or_null(part_name)
	if node != null:
		fallback.free()
		return node
	fallback.name = part_name
	parent.add_child(fallback)
	return fallback


## Instances the editable entity scene for a kind, or null when the project
## runs without it (stripped build); the caller then builds the legacy node.
func _entity_scene(kind: String) -> Node2D:
	if not _entity_scenes.has(kind):
		var path: String = ENTITY_SCENES.get(kind, "")
		var packed: PackedScene = null
		if path != "" and ResourceLoader.exists(path):
			packed = load(path) as PackedScene
		_entity_scenes[kind] = packed
	var cached: Variant = _entity_scenes[kind]
	if cached == null:
		return null
	return (cached as PackedScene).instantiate() as Node2D


func _entity_node(kind: String) -> Node2D:
	var node := _entity_scene(kind)
	return node if node != null else Node2D.new()


func _child_sprite(node: Node, part_name: String, index: int) -> Sprite2D:
	var spr := node.get_node_or_null(part_name) as Sprite2D
	if spr == null and node.get_child_count() > index:
		spr = node.get_child(index) as Sprite2D
	return spr


func _bind_layers() -> void:
	terrain = _part(self, "Terrain", TileMapLayer.new()) as TileMapLayer
	terrain.z_index = 0
	terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain.scale = Vector2.ONE / ART_SCALE

	water = _part(self, "Water", TileMapLayer.new()) as TileMapLayer
	water.z_index = 1
	water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water.scale = Vector2.ONE / ART_SCALE
	var water_style := ShaderMaterial.new()
	water_style.shader = preload("res://assets/shaders/hd2d_water.gdshader")
	water_style.set_shader_parameter("wobble_pixels", 0.0)
	water_style.set_shader_parameter("foam_strength", 0.0)
	water_style.set_shader_parameter("caustic_strength", 0.14)
	water_style.set_shader_parameter("reduced_motion", VfMotion.prefers_reduced_motion())
	water.material = water_style

	props = _part(self, "PropsYSort", Node2D.new()) as Node2D
	props.y_sort_enabled = true
	props.z_index = 2

	actors = _part(self, "Actors", Node2D.new()) as Node2D
	actors.y_sort_enabled = true
	actors.z_index = 3

	foreground = _part(self, "Foreground", Node2D.new()) as Node2D
	foreground.z_index = 10


func _bind_atmosphere() -> void:
	# The editable Atmosphere scene owns the CanvasLayer + full-rect shader
	# quad; the view only sets the per-region parameters below. A stripped
	# project without the scene keeps the legacy code-built layer.
	var scene_layer: Node = null
	if ResourceLoader.exists(ATMOSPHERE_SCENE):
		scene_layer = (load(ATMOSPHERE_SCENE) as PackedScene).instantiate()
	_atmosphere_layer = _part(self, "Atmosphere", scene_layer if scene_layer != null else CanvasLayer.new()) as CanvasLayer
	_atmosphere_layer.layer = 11
	if _atmosphere_layer.has_method("_build"):
		_atmosphere_layer._build()
	if _atmosphere_layer.has_method("material"):
		_atmosphere = _atmosphere_layer.material()
	if _atmosphere == null:
		var grade := _part(_atmosphere_layer, "Grade", ColorRect.new()) as ColorRect
		grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_atmosphere = grade.material as ShaderMaterial
		if _atmosphere == null:
			_atmosphere = ShaderMaterial.new()
			_atmosphere.shader = preload("res://assets/shaders/hd2d_atmosphere.gdshader")
			grade.material = _atmosphere
	_atmosphere.set_shader_parameter("tint_strength", ATMOSPHERE_PRESETS.tint_strength)
	_atmosphere.set_shader_parameter("vignette_strength", ATMOSPHERE_PRESETS.vignette_strength)
	_atmosphere.set_shader_parameter("dither_strength", ATMOSPHERE_PRESETS.dither_strength)


## Living-world presentation: ambient particles, water shimmer, regional
## colour and glows. The scene node carries the editable profile resource;
## a bare WorldView builds an empty one and stays visually unchanged.
func _bind_environment() -> void:
	environment = _part(self, "RegionEnvironment", RegionEnvironment.new()) as RegionEnvironment
	if environment == null:
		return
	environment.tier = VfxTier.current_tier()
	_session_motion = VfTheme.session_reduced_motion
	environment.reduced_motion = VfMotion.prefers_reduced_motion() or VfTheme.session_reduced_motion


func _apply_region_environment() -> void:
	if environment == null:
		return
	if _session_motion != VfTheme.session_reduced_motion:
		_session_motion = VfTheme.session_reduced_motion
		environment.reduced_motion = _session_motion or VfMotion.prefers_reduced_motion()
	var view_size := Vector2(get_viewport_rect().size) / ART_SCALE
	var view_rect := Rect2(cam_pos, view_size)
	if state.map_index == _env_applied_map and view_rect == _env_applied_view and _runtime_glows.size() == _env_applied_glows:
		return
	_env_applied_map = state.map_index
	_env_applied_view = view_rect
	_env_applied_glows = _runtime_glows.size()
	environment.set_runtime_glows(_runtime_glows, Color(1.0, 0.84, 0.5), 26.0)
	environment.apply_region(state.map_index, view_rect, water)


## Event-driven field effects (movement dust, portal/quest bursts). Purely
## presentational: nothing here feeds back into world state.
func _bind_field_vfx() -> void:
	_vfx = _part(self, "FieldVfx", FieldVfx.new()) as FieldVfx
	if _vfx == null:
		return
	_vfx.reduced_motion = VfMotion.prefers_reduced_motion() or VfTheme.session_reduced_motion


func burst(kind: String, at: Vector2) -> void:
	if _vfx != null:
		_vfx.burst(kind, at)


func _emit_movement_dust(center: Vector2) -> void:
	if _vfx == null:
		return
	var motion := center - _vfx_last_center
	_vfx_last_center = center
	if motion.length_squared() < 0.0001:
		_dust_travel = 0.0
		return
	_dust_travel += motion.length()
	if _dust_travel < 9.0:
		return
	_dust_travel = 0.0
	_vfx.burst("dust", center + Vector2(0, 7))


func _bind_camera() -> void:
	camera = _part(self, "Camera", Camera2D.new()) as Camera2D
	camera.enabled = true
	camera.zoom = Vector2(ART_SCALE, ART_SCALE)


func _make_tileset() -> TileSet:
	if _tileset_cache != null:
		return _tileset_cache
	_modern_terrain = ResourceLoader.exists(Visuals.TERRAIN)
	if _modern_terrain:
		terrain.scale = Vector2.ONE / ART_SCALE
		water.scale = Vector2.ONE / ART_SCALE
		var saved := _load_saved_tileset()
		if saved != null:
			_tileset_cache = saved
			return saved
	else:
		terrain.scale = Vector2.ONE
		water.scale = Vector2.ONE
	var ts := TileSet.new()
	var src := TileSetAtlasSource.new()
	if _modern_terrain:
		ts.tile_size = Vector2i(32, 32)
		src.texture = load(Visuals.TERRAIN)
		src.texture_region_size = Vector2i(32, 32)
		var base_columns := WorldArt.TERRAIN_V2_COLS - WorldArt.WATER_FRAMES
		for y in WorldArt.TERRAIN_V2_ROWS:
			for x in base_columns:
				src.create_tile(Vector2i(x, y))
			src.create_tile(Vector2i(WorldArt.water_column(0), y))
		# Water tiles animate through the TileSet itself (same layout as the
		# saved resource built by tools/build_terrain_tileset.gd).
		for y in WorldArt.TERRAIN_V2_ROWS:
			var water_base := Vector2i(WorldArt.water_column(0), y)
			src.set_tile_animation_frames_count(water_base, WorldArt.WATER_FRAMES)
			for frame in WorldArt.WATER_FRAMES:
				src.set_tile_animation_frame_duration(water_base, frame, 1.0 / 3.0)
	else:
		ts.tile_size = Vector2i(TILE, TILE)
		src.texture = WorldArt.tile_atlas()
		src.texture_region_size = Vector2i(TILE, TILE)
		for i in range(WorldArt.ATLAS_COLS):
			src.create_tile(Vector2i(i, 0))
	ts.add_source(src, 0)
	_tileset_cache = ts
	return ts


## The saved TileSet is only used while it still matches the runtime constants;
## otherwise the code path above rebuilds it (same fallback pattern as scenes).
func _load_saved_tileset() -> TileSet:
	if not ResourceLoader.exists(TERRAIN_TILESET_PATH):
		return null
	var ts := load(TERRAIN_TILESET_PATH) as TileSet
	if ts == null or ts.tile_size != Vector2i(32, 32) or ts.get_source_count() != 1:
		return null
	var src := ts.get_source(0) as TileSetAtlasSource
	if src == null or src.texture == null or src.texture.resource_path != Visuals.TERRAIN:
		return null
	if src.texture_region_size != Vector2i(32, 32):
		return null
	if src.get_atlas_grid_size() != Vector2i(WorldArt.TERRAIN_V2_COLS, WorldArt.TERRAIN_V2_ROWS):
		return null
	return ts


func _clear_children(node: Node, keep: Node = null) -> void:
	for child in node.get_children():
		if child == keep:
			continue
		node.remove_child(child)
		child.queue_free()


func _rebuild_map() -> void:
	built_map = state.map_index
	_field_lighting = null
	if RegionEnvironment.lighting_enabled() and environment != null and environment.profile_set != null:
		_field_lighting = environment.profile_set.profile_for(built_map)
	if player_node != null:
		var projection := player_node.get_node_or_null("ProjectedShadow")
		if projection != null:
			player_node.remove_child(projection)
			projection.queue_free()
		_add_projected_shadow(player_node, 20.0)
	if _atmosphere != null:
		_atmosphere.set_shader_parameter("top_tint", ATMOSPHERE_PRESETS.top_tint(built_map))
		_atmosphere.set_shader_parameter("bottom_tint", ATMOSPHERE_PRESETS.bottom_tint)
	var ts := _make_tileset()
	terrain.tile_set = ts
	water.tile_set = ts
	terrain.clear()
	water.clear()
	_clear_children(props)
	_clear_children(foreground)
	_portal_nodes.clear()
	_canopy.clear()
	_chest_nodes.clear()
	_gate_nodes.clear()
	_enemy_nodes.clear()
	_trainer_nodes.clear()
	_crate_node = null
	_entity_tiles.clear()
	_decor.clear()
	_flower_texture = null
	_collect_entity_tiles()
	_scenery.clear()
	_scenery_near.clear()
	_scenery_chunk = Vector2i(-9999, -9999)

	var d: Dictionary = defs.map_def(state.map_index)
	var w := int(d.get("w", 0))
	var h := int(d.get("h", 0))
	var tiles: Array = d.get("tiles", [])
	for ty in range(h):
		for tx in range(w):
			var id := int(tiles[ty * w + tx])
			var row: int = int(state.map_index) * 8 + posmod(hash(Vector2i(tx, ty)), 8) if _modern_terrain else 0
			var cell := Vector2i(tx, ty)
			if id == 6:
				if _modern_terrain:
					# Painted editor cells win over the procedural shade row.
					var water_authored: Variant = defs.water_atlas(state.map_index, cell)
					var water_atlas: Vector2i = water_authored if water_authored is Vector2i else Vector2i(WorldArt.water_column(0), row)
					water.set_cell(cell, 0, water_atlas)
				else:
					water.set_cell(cell, 0, Vector2i(6, 0))
			else:
				var terrain_authored: Variant = defs.terrain_atlas(state.map_index, cell) if _modern_terrain else null
				var terrain_atlas: Vector2i = terrain_authored if terrain_authored is Vector2i else Vector2i(id, row)
				terrain.set_cell(cell, 0, terrain_atlas)

	_build_authored_visual()
	_bridge_painted = false
	if controller != null and controller.director != null and controller.director.bridge_open():
		_paint_bridge()

	_build_props()
	_build_actors()
	_build_authored_decor()
	_build_canopy()
	_update_scenery(true)
	_rebuild_player_texture(true)


## The region scene may carry a `VisualTerrain` layer painted with a newer
## terrain TileSet. It is purely visual: the legacy Terrain/Water cells above
## stay the collision source, so gameplay is untouched. The layer is
## recreated per map rebuild from the saved scene template.
func _build_authored_visual() -> void:
	if _authored_visual != null:
		_authored_visual.queue_free()
		_authored_visual = null
	if defs.region_layout == null or not defs.region_layout.has_method("visual_terrain"):
		return
	var template: Node = defs.region_layout.visual_terrain(state.map_index)
	if template == null:
		return
	var visual := template.duplicate() as TileMapLayer
	if visual == null:
		return
	visual.name = "AuthoredVisualTerrain"
	visual.z_index = 1
	# A candidate layer authored for development stays hidden outside editor F5 /
	# qa_bridge (and with --legacy-art), so production keeps the legacy look.
	if bool(visual.get_meta("development_preview", false)) and not DevelopmentPreview.candidates_enabled():
		visual.visible = false
	add_child(visual)
	move_child(visual, water.get_index() + 1)
	_authored_visual = visual


## Bab 4: once the basis bridge is solved, replace the four water cells with
## the authored dock/plank terrain tile so the crossing is visible and walkable.
func _paint_bridge() -> void:
	_bridge_painted = true
	var rect: Rect2i = controller.director.basis_bridge.data.bridge_rect
	for ty in range(rect.position.y, rect.position.y + rect.size.y):
		for tx in range(rect.position.x, rect.position.x + rect.size.x):
			var cell := Vector2i(tx, ty)
			var row: int = int(state.map_index) * 8 + posmod(hash(cell), 8) if _modern_terrain else 0
			water.erase_cell(cell)
			# The authored VisualTerrain layer draws above the legacy water, so
			# its cell must be cleared too or the planks stay hidden under it.
			if _authored_visual != null:
				_authored_visual.erase_cell(cell)
			terrain.set_cell(cell, 0, Vector2i(10, row))


func _build_props() -> void:
	for p in defs.portals_on(state.map_index):
		var r: Array = p["rect"]
		var node := _entity_node("portal")
		node.position = Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
		var glow := _part(node, "Glow", Sprite2D.new()) as Sprite2D
		glow.texture = _glow_texture
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glow.modulate = Color(0.2, 0.9, 0.8, 0.22)
		glow.scale = Vector2(1.2, 0.8)
		var anim := node.get_node_or_null("Anim") as AnimatedSprite2D
		var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
		var portal_tex := WorldArt.portal_texture()
		if anim != null and anim.sprite_frames != null and portal_tex != null:
			anim.visible = true
			spr.visible = false
			_fit_anim(anim, portal_tex, 24.0)
			anim.offset = Vector2(0, -4)
			# Native autoplay owns the frames; only the per-portal phase differs.
			anim.play(&"idle")
			anim.frame = posmod(_portal_nodes.size(), anim.sprite_frames.get_frame_count(&"idle"))
		else:
			if anim != null:
				anim.visible = false
			spr.visible = true
			spr.texture = portal_tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = true
			_fit_actor(spr, spr.texture, 24.0)
			spr.offset = Vector2(0, -4)
		props.add_child(node)
		_portal_nodes.append(node)

	for s in defs.signs_on(state.map_index):
		var t: Array = s["tile"]
		var node := _entity_node("sign")
		node.position = Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 16.0)
		var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
		spr.texture = WorldArt.sign_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -8)
		props.add_child(node)

	for c in defs.chests_on(state.map_index):
		var t: Array = c["tile"]
		var node := _entity_node("chest")
		node.position = Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 16.0)
		var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
		spr.texture = WorldArt.chest_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		_fit_actor(spr, spr.texture, 16.0)
		props.add_child(node)
		_chest_nodes[str(c["stable_id"])] = node

	for g in defs.gates_on(state.map_index):
		var r: Array = g["rect_px"]
		var node := _entity_node("gate")
		node.position = Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]))
		var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
		spr.texture = WorldArt.gate_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -16)
		props.add_child(node)
		_gate_nodes[str(g["stable_id"])] = node

	for pl in defs.plates_on(state.map_index):
		var t: Array = pl["tile"]
		var node := _entity_node("plate")
		node.position = Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 16.0)
		var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
		spr.texture = WorldArt.plate_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -8)
		props.add_child(node)

	if not defs.crates_on(state.map_index).is_empty():
		_crate_node = _entity_node("crate")
		var crate_tile: Vector2i = state.crate_tile(state.map_index)
		_crate_node.position = Vector2(float(crate_tile.x) * TILE + 8.0, float(crate_tile.y) * TILE + 16.0)
		var spr := _part(_crate_node, "Sprite", Sprite2D.new()) as Sprite2D
		spr.texture = WorldArt.crate_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.offset = Vector2(0, -8)
		props.add_child(_crate_node)

	# Authored static decor (Kampung's tree lamps, bushes and Batch C props) is
	# instanced by _build_authored_decor into the y-sorted Actors layer.


## Authored static decor from the region scene (tree lamps, bushes, Batch C
## environment props). Each prop joins the y-sorted Actors layer on its own so
## tall props interleave with the player instead of being pinned under every
## actor; trees register for the canopy fade so walking behind them never
## hides the player. The scene stays the source of truth.
func _build_authored_decor() -> void:
	_authored_canopy.clear()
	_runtime_glows.clear()
	_authored_scenery_clearance = Rect2i()
	if defs.region_layout == null or not defs.region_layout.has_method("decor"):
		return
	var template: Node = defs.region_layout.decor(state.map_index)
	if template == null:
		return
	var decor := template.duplicate() as Node2D
	var composition := decor.get_node_or_null("RegionalComposition") as Node2D
	if composition != null:
		if not ProjectSettings.get_setting(REGIONAL_COMPOSITION_SETTING, false):
			composition.free()
		else:
			var clearance := composition.get_node_or_null("SceneryClearance") as ReferenceRect
			if clearance != null:
				var top_left := (clearance.position / TILE).floor()
				var end := ((clearance.position + clearance.size) / TILE).ceil()
				_authored_scenery_clearance = Rect2i(Vector2i(top_left), Vector2i(end - top_left))
	var authored: Array[Node2D] = []
	_collect_authored_props(decor, authored)
	for prop in authored:
		if bool(prop.get_meta("advanced_puzzle", false)) and not controller.advanced_puzzles_enabled():
			continue
		var parent := prop.get_parent()
		if parent != null:
			parent.remove_child(prop)
		actors.add_child(prop)
		if str(prop.get("prop_id")).contains("tree"):
			_authored_canopy.append(prop)
		var prop_id := str(prop.get("prop_id"))
		if prop_id.contains("lamp"):
			_runtime_glows.append(prop.position)
		if prop_id.contains("tree") or prop_id.contains("house") or prop_id.contains("stall"):
			_add_projected_shadow(prop, 34.0 / maxf(0.25, absf(prop.scale.x)))
	decor.free()


## Picks prop instances (nodes carrying the prop script) out of a Decor tree.
func _collect_authored_props(node: Node, out: Array[Node2D]) -> void:
	for child in node.get_children():
		if not child is Node2D:
			continue
		var item := child as Node2D
		if item.get("prop_id") != null:
			out.append(item)
		else:
			_collect_authored_props(item, out)


func _build_actors() -> void:
	_clear_children(actors, player_node)
	_npc_nodes.clear()
	for npc in defs.npcs_on(state.map_index):
		var center := _center_of(npc)
		var variant := int(npc.get("variant", 0))
		var art := Visuals.npc(npc)
		var node := _actor_node(center, art if art != null else WorldArt.npc_texture(variant, Vector2.DOWN), 24.0 if art != null else 16.0, "npc")
		node.name = str(npc["stable_id"]).replace(":", "_")
		actors.add_child(node)
		_npc_nodes[str(npc["stable_id"])] = node
	for enemy in defs.enemies_on(state.map_index):
		var boss: bool = controller.director.is_boss(enemy) if controller != null and controller.director != null else false
		var art := CombatArt.foe(int(enemy.get("visual_kind", 0)), boss)
		var node := _actor_node(_center_of(enemy), art if art != null else (WorldArt.crystal_texture() if boss else WorldArt.enemy_texture()), 28.0 if boss else (23.0 if art != null else 16.0), "enemy")
		node.name = str(enemy["stable_id"]).replace(":", "_")
		actors.add_child(node)
		if not boss:
			_apply_enemy_flipbook(node, int(enemy.get("visual_kind", 0)))
		_enemy_nodes[str(enemy["stable_id"])] = {"node": node, "data": enemy}
	for tr in defs.trainers_on(state.map_index):
		var patrol: Array = tr["patrol"]["a"]
		var art := CombatArt.foe(3)
		var trainer_center: Vector2 = controller.trainer_position(tr) if controller != null else Vector2(float(patrol[0]) + 8.0, float(patrol[1]) + 8.0)
		var node := _actor_node(trainer_center, art if art != null else WorldArt.trainer_texture(), 25.0 if art != null else 16.0, "trainer")
		node.name = str(tr["stable_id"]).replace(":", "_")
		actors.add_child(node)
		_trainer_nodes[str(tr["stable_id"])] = {"node": node, "data": tr}


## Enemy idle loop. Vol.3 frames are used only where the identity matches
## (verified in EnemyPresentation); otherwise the original 32x32 sheet stays.
func _apply_enemy_flipbook(node: Node2D, kind: int) -> void:
	var anim := node.get_node_or_null("Anim") as AnimatedSprite2D
	if anim == null:
		return
	var animation := EnemyPresentation.idle_animation(kind, false)
	var frames := EnemyPresentation.frames()
	if animation == &"" or frames == null or not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		frames = EnemyPresentation.legacy_frames()
		animation = EnemyPresentation.legacy_animation(kind)
	if frames == null or not frames.has_animation(animation) or frames.get_frame_count(animation) == 0:
		return
	anim.sprite_frames = frames
	var sprite := node.get_node_or_null("Sprite") as Sprite2D
	if sprite != null:
		sprite.visible = false
	anim.visible = true
	anim.animation = animation
	anim.play()
	var texture := anim.sprite_frames.get_frame_texture(animation, 0)
	if texture != null:
		anim.scale = Vector2.ONE * 23.0 / maxf(1.0, float(texture.get_height()))
		# Vol.3 strips keep the feet 8 px above the frame bottom (metadata
		# "anchor_margin"); legacy frames are feet-at-bottom.
		var margin := float(anim.sprite_frames.get_meta("anchor_margin", 0))
		anim.offset = Vector2(0, -(float(texture.get_height()) * 0.5 - margin))


func _center_of(rec: Dictionary) -> Vector2:
	_ensure_rust()
	if _rust != null:
		return _rust.call("center_of", rec)
	return _gd_center_of(rec)


func _gd_center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 8.0)
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	return Vector2.ZERO


func _actor_node(center: Vector2, texture: Texture2D, height := 16.0, kind := "actor") -> Node2D:
	var node := _entity_node(kind)
	node.position = Vector2(center.x, center.y + 8.0)
	var shadow := _part(node, "Shadow", Sprite2D.new()) as Sprite2D
	shadow.texture = _shadow_texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.centered = true
	shadow.offset = Vector2(0, -1)
	shadow.scale = Vector2(maxf(1.0, height / 18.0), maxf(1.0, height / 24.0))
	var spr := _part(node, "Sprite", Sprite2D.new()) as Sprite2D
	spr.texture = texture
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = true
	_fit_actor(spr, texture, height)
	_add_projected_shadow(node, height)
	return node


func _add_projected_shadow(node: Node2D, height: float) -> void:
	if _field_lighting == null or _shadow_texture == null:
		return
	var reach := height * _field_lighting.shadow_length
	if reach < 2.0:
		return
	var direction := _field_lighting.shadow_direction.normalized()
	if direction.is_zero_approx():
		return
	var shadow := Sprite2D.new()
	shadow.name = "ProjectedShadow"
	shadow.texture = _shadow_texture
	shadow.position = direction * reach * 0.42
	shadow.rotation = direction.angle()
	var pixels := _shadow_texture.get_size()
	shadow.scale = Vector2(reach * 1.35 / pixels.x, height * 0.28 / pixels.y)
	shadow.modulate = Color(0.59, 0.63, 0.70, 0.52)
	shadow.z_index = -1
	node.add_child(shadow)


func _fit_actor(sprite: Sprite2D, texture: Texture2D, height: float) -> void:
	if texture == null:
		return
	_ensure_rust()
	if _rust == null:
		_gd_fit_actor(sprite, texture, height)
		return
	sprite.texture = texture
	var metrics: Dictionary = _rust.call("fit_metrics", float(texture.get_height()), height)
	sprite.scale = Vector2.ONE * float(metrics["scale"])
	sprite.offset = metrics["offset"]


func _gd_fit_actor(sprite: Sprite2D, texture: Texture2D, height: float) -> void:
	if texture == null:
		return
	sprite.texture = texture
	sprite.scale = Vector2.ONE * height / maxf(1.0, float(texture.get_height()))
	sprite.offset = Vector2(0, -float(texture.get_height()) * 0.5)


## Same fit for an AnimatedSprite2D frame.
func _fit_anim(anim: AnimatedSprite2D, texture: Texture2D, height: float) -> void:
	if texture == null or anim == null:
		return
	_ensure_rust()
	if _rust == null:
		_gd_fit_anim(anim, texture, height)
		return
	var metrics: Dictionary = _rust.call("fit_metrics", float(texture.get_height()), height)
	anim.scale = Vector2.ONE * float(metrics["scale"])
	anim.offset = metrics["offset"]


func _gd_fit_anim(anim: AnimatedSprite2D, texture: Texture2D, height: float) -> void:
	if texture == null or anim == null:
		return
	anim.scale = Vector2.ONE * height / maxf(1.0, float(texture.get_height()))
	anim.offset = Vector2(0, -float(texture.get_height()) * 0.5)


func _bind_player() -> void:
	player_node = _part(actors, "Player", _entity_node("player")) as Node2D
	var shadow := _part(player_node, "Shadow", Sprite2D.new()) as Sprite2D
	shadow.texture = _shadow_texture
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.centered = true
	shadow.offset = Vector2(0, -1)
	player_anim = player_node.get_node_or_null("Anim") as AnimatedSprite2D
	if player_anim != null and player_anim.sprite_frames == null:
		player_anim = null
	if player_anim != null:
		# Candidate field cycles are the normal editor/QA presentation; the
		# approved resource stays the fallback in production and --legacy-art.
		if DevelopmentPreview.candidates_enabled():
			var field_candidate := load(FIELD_CANDIDATE_FRAMES) as SpriteFrames
			if field_candidate != null:
				player_anim.sprite_frames = field_candidate
		return
	player_sprite = _part(player_node, "Sprite", Sprite2D.new()) as Sprite2D
	player_sprite.texture = WorldArt.player_texture(Vector2.DOWN)
	player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_sprite.centered = true
	player_sprite.offset = Vector2(0, -8)


## Keep the legacy draw order even if the editable scene reorders the layers.
func _ensure_layer_order() -> void:
	var ordered: Array[Node] = [terrain, water, props, actors, foreground]
	if environment != null:
		ordered.append(environment)
	if _atmosphere_layer != null:
		ordered.append(_atmosphere_layer)
	if camera != null:
		ordered.append(camera)
	var index := 0
	for node in ordered:
		if node.get_parent() != self:
			continue
		move_child(node, index)
		index += 1
	if player_node != null and player_node.get_parent() == actors:
		actors.move_child(player_node, 0)


func _rebuild_player_texture(force := false) -> void:
	if player_sprite == null and player_anim == null:
		return
	var displaced: bool = state.player_pos.distance_squared_to(_last_player_pos) > 0.0001
	_last_player_pos = state.player_pos
	_move_hold = 0.2 if displaced else maxf(0.0, _move_hold - get_process_delta_time())
	var moved: bool = _move_hold > 0.0
	var facing := _presentation_facing()
	var sprinting: bool = state.sprinting and moved
	var frame := int(_time * (10.0 if sprinting else 7.0)) % 3 if moved else 0
	# The pack actor advances its own frames; moved/sprinting are part of the
	# state key so a sprint start or release switches animation even when the
	# sampled frame index happens to repeat.
	if not force and facing == _player_facing and frame == _last_walk_frame \
			and moved == _last_moved and sprinting == _last_sprinting:
		return
	_player_facing = facing
	_last_walk_frame = frame
	_last_moved = moved
	_last_sprinting = sprinting
	if player_anim != null:
		_apply_player_animation(frame, moved)
		return
	var art := Visuals.hero(facing, frame != 0)
	_fit_actor(player_sprite, art if art != null else WorldArt.player_texture(facing, frame), 26.0 if art != null else 16.0)


## Face the NPC being talked to without mutating authoritative world state.
func _presentation_facing() -> Vector2:
	var base: Vector2 = state.facing
	if controller == null or not controller.dialogue_active:
		return base
	var near: Dictionary = controller.nearest
	if str(near.get("kind", "")) != "npc" or not near.has("data"):
		return base
	var delta: Vector2 = _center_of(near["data"]) - controller.player_center()
	if delta.length_squared() < 0.001:
		return base
	if absf(delta.x) >= absf(delta.y):
		return Vector2(signf(delta.x), 0.0)
	return Vector2(0.0, signf(delta.y))


## The nearby NPC turns toward the player while it is the interaction target;
## everyone else keeps their authored facing. Purely visual.
func _update_npc_facing(center: Vector2) -> void:
	var near_id := ""
	if controller != null and controller.nearest.get("kind", "") == "npc":
		near_id = str(controller.nearest.get("id", ""))
	for sid in _npc_nodes.keys():
		var node: Node2D = _npc_nodes[sid]
		if not is_instance_valid(node):
			continue
		var spr := node.get_node_or_null("Sprite") as Sprite2D
		if spr == null:
			continue
		spr.flip_h = sid == near_id and node.position.x > center.x


## Animation data lives in the editable SpriteFrames resource; timing and the
## chosen frame stay in code. Direction order matches WorldArt.dir_row:
## 0 down, 1 left, 2 right, 3 up.
func _apply_player_animation(frame: int, moved: bool) -> void:
	var direction := WorldArt.dir_row(state.facing)
	# Pack actor sets are self-describing (meta "pack_actor"): 4-direction
	# idle_<dir>/walk_<dir>/run_<dir> animations with the feet on the frame bottom.
	if bool(player_anim.sprite_frames.get_meta("pack_actor", false)):
		_apply_pack_player_animation(direction, moved)
		return
	# The playable character is the modern field model (vektor-field.png);
	# the Aseprite sheet is only the fallback when it is unavailable.
	var modern := Visuals.hero(state.facing, frame != 0) != null
	var legacy := not modern and ResourceLoader.exists(WorldArt.HERO_SHEET)
	if not legacy and not modern:
		_apply_player_fallback(frame)
		return
	player_anim.visible = true
	var animation := ""
	var index := 0
	if modern:
		animation = "walk" if frame != 0 else "idle"
		index = direction
	else:
		# The Aseprite hero sheet has a real three-frame walk cycle.
		animation = "walk_legacy" if frame != 0 else "idle_legacy"
		index = direction * 3 + frame if frame != 0 else direction
	if not player_anim.sprite_frames.has_animation(animation):
		return
	index = clampi(index, 0, player_anim.sprite_frames.get_frame_count(animation) - 1)
	if player_anim.animation != animation:
		player_anim.animation = animation
	player_anim.frame = index
	var texture := player_anim.sprite_frames.get_frame_texture(animation, index)
	if texture != null:
		player_anim.scale = Vector2.ONE * (32.0 if legacy else 26.0) / maxf(1.0, float(texture.get_height()))
		player_anim.offset = Vector2(0, -float(texture.get_height()) * 0.5)


## Plays the 4-direction pack set. The AnimatedSprite2D advances the cycle
## itself, so only a direction/state change touches the frame. Walk and run are
## dedicated authored cycles: speed_scale stays 1 so the 11 fps run is not
## multiplied by the old 1.35 sprint factor.
func _apply_pack_player_animation(direction: int, moving: bool) -> void:
	_ensure_rust()
	if _rust == null:
		_gd_apply_pack_player_animation(direction, moving)
		return
	var available: Array = []
	for animation_name in player_anim.sprite_frames.get_animation_names():
		available.append(str(animation_name))
	var animation := str(_rust.call("pack_animation", direction, moving, state.sprinting, available))
	if animation == "":
		return
	player_anim.visible = true
	# A dedicated run keeps its authored 11 fps. Only the legacy fallback keeps
	# the old 1.35x sprint speed-up on the walk cycle.
	player_anim.speed_scale = float(_rust.call("pack_speed_scale", moving, state.sprinting, animation))
	if player_anim.animation != animation:
		player_anim.animation = animation
		player_anim.frame = 0
	# A freshly loaded AnimatedSprite2D has its animation assigned but is not
	# playing; restart only when stopped so the cycle is never reset per tick.
	if not player_anim.is_playing():
		player_anim.play()
	var target := float(player_anim.sprite_frames.get_meta("target_height", 32.0))
	var texture := player_anim.sprite_frames.get_frame_texture(animation, 0)
	if texture != null:
		var metrics: Dictionary = _rust.call("fit_metrics", float(texture.get_height()), target)
		player_anim.scale = Vector2.ONE * float(metrics["scale"])
		player_anim.offset = metrics["offset"]


func _gd_apply_pack_player_animation(direction: int, moving: bool) -> void:
	var dir_name: String = ["down", "left", "right", "up"][direction]
	var animation := "idle_" + dir_name
	if moving:
		animation = ("run_" if state.sprinting and player_anim.sprite_frames.has_animation("run_" + dir_name) else "walk_") + dir_name
	if not player_anim.sprite_frames.has_animation(animation):
		animation = ("walk_" if moving else "idle_") + dir_name
	if not player_anim.sprite_frames.has_animation(animation):
		return
	player_anim.visible = true
	# A dedicated run keeps its authored 11 fps. Only the legacy fallback keeps
	# the old 1.35x sprint speed-up on the walk cycle.
	player_anim.speed_scale = 1.35 if (moving and state.sprinting and not animation.begins_with("run_")) else 1.0
	if player_anim.animation != animation:
		player_anim.animation = animation
		player_anim.frame = 0
	# A freshly loaded AnimatedSprite2D has its animation assigned but is not
	# playing; restart only when stopped so the cycle is never reset per tick.
	if not player_anim.is_playing():
		player_anim.play()
	var target := float(player_anim.sprite_frames.get_meta("target_height", 32.0))
	var texture := player_anim.sprite_frames.get_frame_texture(animation, 0)
	if texture != null:
		player_anim.scale = Vector2.ONE * target / maxf(1.0, float(texture.get_height()))
		player_anim.offset = Vector2(0, -float(texture.get_height()) * 0.5)


## Last resort when no actor sheet exists: the procedural Sprite2D.
func _apply_player_fallback(frame: int) -> void:
	player_anim.visible = false
	if player_sprite == null:
		player_sprite = player_node.get_node_or_null("SpriteFallback") as Sprite2D
		if player_sprite == null:
			player_sprite = Sprite2D.new()
			player_sprite.name = "SpriteFallback"
			player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			player_sprite.centered = true
			player_node.add_child(player_sprite)
	_fit_actor(player_sprite, WorldArt.player_texture(state.facing, frame), 16.0)


func _build_canopy() -> void:
	if _modern_terrain:
		# Modern scenery is streamed around the camera and y-sorted below.
		return
	for pos in CANOPY_SPOTS.get(state.map_index, []):
		var spr := Sprite2D.new()
		spr.texture = WorldArt.canopy_texture()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.position = pos
		foreground.add_child(spr)
		_canopy.append(spr)


# --- Streamed regional landmarks / trees --------------------------------

## Marks every tile under an entity plus its 8 neighbours as off-limits for
## scenery and ground decoration.
func _collect_entity_tiles() -> void:
	for kind in ["npcs", "enemies", "trainers", "chests", "signs", "portals", "gates", "plates"]:
		for rec in defs.entities_on(kind, state.map_index):
			var tile := _record_tile(rec)
			if tile.x < 0:
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					_entity_tiles[tile + Vector2i(dx, dy)] = true


func _record_tile(rec: Dictionary) -> Vector2i:
	_ensure_rust()
	if _rust != null:
		return _rust.call("record_tile", rec)
	return _gd_record_tile(rec)


func _gd_record_tile(rec: Dictionary) -> Vector2i:
	var point := Vector2(-1, -1)
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2i(int(t[0]), int(t[1]))
	if rec.has("center"):
		var c: Array = rec["center"]
		point = Vector2(float(c[0]), float(c[1]))
	elif rec.has("position"):
		var p: Array = rec["position"]
		point = Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	elif rec.has("rect"):
		var r: Array = rec["rect"]
		point = Vector2(float(r[0]) + float(r[2]) * 0.5, float(r[1]) + float(r[3]) * 0.5)
	elif rec.has("rect_px"):
		var rp: Array = rec["rect_px"]
		point = Vector2(float(rp[0]) + float(rp[2]) * 0.5, float(rp[1]) + float(rp[3]) * 0.5)
	elif rec.has("patrol"):
		var a: Array = rec["patrol"]["a"]
		point = Vector2(float(a[0]) + 8.0, float(a[1]) + 8.0)
	if point.x < 0.0:
		return Vector2i(-1, -1)
	return Vector2i(floori(point.x / TILE), floori(point.y / TILE))


func _scenery_for(tile: Vector2i, map_id: int) -> Array:
	if _entity_tiles.has(tile):
		return []
	for marker in LANDMARKS.get(map_id, []):
		if tile == Vector2i(marker[0], marker[1]):
			return [int(marker[2]), float(marker[3])]
		# Reserve adjacent solid anchors so the landmark is never duplicated.
		if tile.distance_to(Vector2i(marker[0], marker[1])) < 2.0:
			return []
	if _authored_scenery_clearance.has_point(tile):
		return []
	if defs.tile_at(map_id, tile.x, tile.y) != 1:
		return []
	var adjacent := 0
	for offset in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
		if defs.tile_at(map_id, tile.x + offset.x, tile.y + offset.y) != 1:
			adjacent += 1
	# Sparse anchor lattice keeps forests varied and avoids thousands of nodes.
	if adjacent < 3 and not (tile.x % 2 == 0 and tile.y % 2 == 0):
		if adjacent == 0 or posmod(tile.x + tile.y, 2) != 0:
			return []
	var seed := posmod(tile.x * 19 + tile.y * 37, 4)
	var kind := 0 if seed != 1 else 1
	if map_id == 2 or map_id == 3: kind = 4
	elif map_id == 4: kind = 3 if seed == 0 else 4
	elif map_id == 5: kind = 7 if seed == 0 else 4
	elif map_id == 6: kind = 6 if seed == 0 else 0
	elif map_id == 7: kind = 4 if seed == 0 else 1
	return [kind, 29.0 + float(seed) * 2.5]


func _update_scenery(force := false) -> void:
	if not _modern_terrain:
		return
	var map_id: int = state.map_index
	var center := Vector2i(floori(state.player_pos.x / 64.0), floori(state.player_pos.y / 64.0))
	if not force and center == _scenery_chunk:
		return
	_scenery_chunk = center
	var steps := center * 4
	var dimensions: Vector2i = defs.map_size_tiles(map_id)
	var required: Dictionary = {}
	for y in range(maxi(0, steps.y - 15), mini(dimensions.y, steps.y + 19)):
		for x in range(maxi(0, steps.x - 13), mini(dimensions.x, steps.x + 17)):
			var key := Vector2i(x, y)
			var desc := _scenery_for(key, map_id)
			if desc.is_empty(): continue
			required[key] = true
			if _scenery.has(key): continue
			var texture := Visuals.prop(int(desc[0]))
			if texture == null: continue
			var offset := Vector2(posmod(hash(Vector2i(x,y)), 5) - 2, posmod(hash(Vector2i(y,x)), 5) - 2)
			var node := _actor_node(Vector2(x * TILE + 8, y * TILE + 8) + offset, texture, float(desc[1]))
			node.name = "Scenery_%d_%d" % [x, y]
			if int(desc[0]) in [0, 1]:
				var art_variant := node.get_child(1) as Sprite2D
				if art_variant != null:
					art_variant.flip_h = posmod(hash(Vector2i(y, x)), 2) == 1
			if int(desc[0]) in [0, 1]:
				var ground_shadow := node.get_child(0) as Sprite2D
				var canopy := WorldArt.canopy_shadow_texture()
				if ground_shadow != null and canopy != null:
					ground_shadow.texture = canopy
					ground_shadow.scale = Vector2(1.7, 1.0)
					ground_shadow.offset = Vector2(0, -2)
			if int(desc[0]) in [4, 5, 7]:
				var glow := Sprite2D.new()
				glow.texture = _glow_texture
				glow.position = Vector2(0, -float(desc[1]) * 0.48)
				glow.scale = Vector2.ONE * 0.58
				glow.modulate = Color(0.32, 0.90, 0.94, 0.11) if int(desc[0]) != 7 else Color(1.0,0.72,0.33,0.12)
				node.add_child(glow)
			actors.add_child(node)
			_scenery[key] = node
	for key in _scenery.keys():
		if required.has(key): continue
		var node: Node2D = _scenery[key]
		actors.remove_child(node)
		node.queue_free()
		_scenery.erase(key)
	_update_decor(steps, dimensions)


## Only grassy regions get flower scatter; ice, cave, ruins and tower keep
## their own ground.
const DECOR_MAPS := {0: true, 1: true, 6: true, 7: true}
## Transparent flower decal for the scatter. The old source was an atlas cell
## of the terrain tileset - an opaque 32x32 grass tile drawn with alpha, which
## read as a translucent green square around the pond.
const FLOWER_TEXTURE := "res://assets/world/props/kampung/flower_bush.png"


## Sparse flowers on plain grass so the field is not a flat carpet. They
## stream with the scenery window.
func _update_decor(steps: Vector2i, dimensions: Vector2i) -> void:
	var map_id: int = state.map_index
	if not DECOR_MAPS.has(map_id):
		return
	if _flower_texture == null:
		_flower_texture = load(FLOWER_TEXTURE) as Texture2D
	var required: Dictionary = {}
	for y in range(maxi(0, steps.y - 15), mini(dimensions.y, steps.y + 19)):
		for x in range(maxi(0, steps.x - 13), mini(dimensions.x, steps.x + 17)):
			var key := Vector2i(x, y)
			if _decor.has(key):
				required[key] = true
				continue
			if _entity_tiles.has(key) or _scenery.has(key):
				continue
			if defs.tile_at(map_id, x, y) != 0:
				continue
			# Patchy clumps instead of uniform static: a coarse cell picks a
			# patch, then a finer hash thins the flowers inside it.
			if posmod(hash(Vector2i(floori(x / 4.0), floori(y / 4.0))), 6) != 0:
				continue
			if posmod(x * 13 + y * 7, 3) == 0:
				continue
			if _flower_texture == null:
				continue
			var spr := Sprite2D.new()
			spr.texture = _flower_texture
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.centered = true
			spr.scale = Vector2.ONE * _decor_scale(x, y)
			spr.position = Vector2(x * TILE + 8, y * TILE + 8)
			spr.z_index = -1
			spr.modulate = Color(1, 1, 1, 0.85)
			actors.add_child(spr)
			_decor[key] = spr
			required[key] = true
	for key in _decor.keys():
		if required.has(key):
			continue
		var spr: Sprite2D = _decor[key]
		actors.remove_child(spr)
		spr.queue_free()
		_decor.erase(key)


# --- Per-frame sync ------------------------------------------------------

func _sync_camera(center: Vector2, delta: float, map_switched: bool) -> void:
	var logical_size := Vector2(get_viewport_rect().size) / ART_SCALE
	var map_size := Vector2(defs.map_pixel_size(state.map_index))
	if exploration_camera_v2 and camera.has_method("follow_exploration"):
		cam_pos = camera.follow_exploration(center, state.facing, logical_size, map_size, delta, map_switched)
		return
	var target := _camera_target(center, logical_size, map_size)
	cam_pos = target if map_switched else PlayerMover.camera_follow(cam_pos, target)
	# cam_pos is top-left in logical pixels, while Camera2D uses the centre.
	camera.position = (cam_pos + logical_size * 0.5).round()


func _camera_target(center: Vector2, logical_size: Vector2, map_size: Vector2) -> Vector2:
	_ensure_rust()
	if _rust != null:
		return _rust.call("camera_target", center, logical_size, map_size)
	var upper := (map_size - logical_size).max(Vector2.ZERO)
	return (center - logical_size * 0.5).clamp(Vector2.ZERO, upper)


func _decor_scale(x: int, y: int) -> float:
	_ensure_rust()
	if _rust != null:
		return float(_rust.call("decor_scale", x, y))
	return 0.10 + 0.03 * float(posmod(x + y, 3))


func sync(delta: float) -> void:
	_time += delta
	var map_switched: bool = built_map != int(state.map_index)
	if map_switched:
		_rebuild_map()
	var bridge_open: bool = controller.director != null and controller.director.bridge_open()
	if bridge_open != _bridge_painted:
		if bridge_open:
			_paint_bridge()
		else:
			_rebuild_map()
	var center: Vector2 = controller.player_center()
	if player_node != null:
		player_node.position = Vector2(center.x, center.y + 8.0)
	_emit_movement_dust(center)
	_rebuild_player_texture()
	_update_npc_facing(center)
	if camera != null:
		_sync_camera(center, delta, map_switched)
	_apply_region_environment()
	for cs in _canopy:
		var near := absf(cs.position.x - center.x) < 44.0 and absf(cs.position.y - (center.y - 6)) < 36.0
		var target_alpha := 0.28 if near else 1.0
		cs.modulate.a = lerpf(cs.modulate.a, target_alpha, clampf(delta * 8.0, 0.0, 1.0))
	# Authored trees are y-sorted with the player: fade only while the player
	# is behind them, so the character never disappears under a canopy.
	for prop in _authored_canopy:
		if not is_instance_valid(prop):
			continue
		var feet := center + Vector2(0, 8)
		var dy := prop.position.y - feet.y
		var behind := dy > 0.0 and dy < 90.0 and absf(prop.position.x - center.x) < 46.0
		prop.modulate.a = lerpf(prop.modulate.a, 0.34 if behind else 1.0, clampf(delta * 8.0, 0.0, 1.0))
	_update_scenery()
	for key in _scenery:
		var node: Node2D = _scenery[key]
		var distance := node.position - (center + Vector2(0, 8))
		# Fade overlapping foreground only; collision still uses the original grid.
		var near := absf(distance.x) < 15.0 and distance.y > 0 and distance.y < 30.0
		var art := node.get_child(1) as Sprite2D
		art.modulate.a = lerpf(art.modulate.a, 0.43 if near else 1.0, clampf(delta * 10.0, 0.0, 1.0))
	for i in range(_portal_nodes.size()):
		var glow := _child_sprite(_portal_nodes[i], "Glow", 0)
		if glow != null:
			glow.modulate.a = 0.18 + 0.07 * sin(_time * 2.2 + float(i))
		var anim := _portal_nodes[i].get_node_or_null("Anim") as AnimatedSprite2D
		if anim == null or not anim.visible:
			var orb := _child_sprite(_portal_nodes[i], "Sprite", 1)
			if orb != null:
				orb.texture = WorldArt.portal_texture(int(_time * 5.0) + i)
	for sid in _chest_nodes.keys():
		var node: Node2D = _chest_nodes[sid]
		node.visible = not state.chest_taken.has(sid)
	for g in defs.gates_on(state.map_index):
		var gn: Node2D = _gate_nodes.get(str(g["stable_id"]))
		if gn != null:
			gn.visible = not controller.gate_open(g)
	for sid in _enemy_nodes.keys():
		var entry: Dictionary = _enemy_nodes[sid]
		(entry["node"] as Node2D).visible = controller.director.enemy_spawn_allowed(entry["data"])
	for sid in _trainer_nodes.keys():
		var entry: Dictionary = _trainer_nodes[sid]
		var trainer_node := entry["node"] as Node2D
		var trainer_data: Dictionary = entry["data"]
		trainer_node.visible = controller.director.trainer_spawn_allowed(trainer_data)
		if trainer_node.visible:
			trainer_node.position = controller.trainer_position(trainer_data) + Vector2(0, 8)
			var trainer_sprite := trainer_node.get_node_or_null("Sprite") as Sprite2D
			if trainer_sprite != null:
				trainer_sprite.flip_h = controller.trainer_direction(trainer_data).x < 0.0
	if _crate_node != null:
		var crate_tile: Vector2i = state.crate_tile(state.map_index)
		_crate_node.position = Vector2(float(crate_tile.x) * TILE + 8.0, float(crate_tile.y) * TILE + 16.0)
