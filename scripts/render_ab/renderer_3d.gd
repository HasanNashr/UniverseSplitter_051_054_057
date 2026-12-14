extends Node3D
## Renderer B - isolated Node3D world, orthographic Camera3D, 2D pixel sprites
## as billboards, low-poly primitive props, world grid mapped to XZ.
## Reads ABWorldSim only; no 3D physics, no Forward+ effects.
##
## Port ke Rust (gdext): VvRenderer3D memegang matematika murni (tetangga tile
## dinding, posisi kamera ortografis miring, jitter pohon, fade kanopi, palet
## dinding per map); mesh, material dan node tetap di sini. Bila ekstensi tidak
## dimuat, fungsi jatuh ke implementasi GDScript asli (_gd).

const ABArt = preload("res://scripts/render_ab/ab_art.gd")
const TILE := 16
const TILT_DEG := 55.0
const CAM_DIST := 300.0
const ORTHO_SIZE := 360.0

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
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform float speed = 0.06;
void fragment() {
	vec2 uv = UV * 2.0 + vec2(TIME * speed, TIME * speed * 0.6);
	vec3 c = texture(water_tex, uv).rgb;
	c = mix(c, vec3(0.45, 0.75, 0.92), 0.15 + 0.10 * sin(TIME * 2.0 + UV.x * 8.0));
	ALBEDO = c;
}
"""

var sim: RefCounted
var camera: Camera3D
var ground_mi: MeshInstance3D
var wall_mi: MeshInstance3D
var water_mi: MeshInstance3D
var props_root: Node3D
var actors_root: Node3D
var canopy_root: Node3D
var player_node: Node3D
var player_sprite: Sprite3D
var crystal_light: OmniLight3D
var actor_nodes: Dictionary = {}
var gate_nodes: Dictionary = {}
var canopy_mats: Array[StandardMaterial3D] = []
var built_map := -1


func build(sim_ref: RefCounted) -> void:
	sim = sim_ref
	name = "Renderer3D"
	_build_environment()
	_build_layers()
	_rebuild_map()
	_build_player()
	_build_camera()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#081725")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.72)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.name = "Environment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.1
	sun.shadow_enabled = false  # blob shadows by default on Compatibility/Web
	add_child(sun)


func _build_layers() -> void:
	ground_mi = MeshInstance3D.new()
	ground_mi.name = "Ground"
	add_child(ground_mi)
	wall_mi = MeshInstance3D.new()
	wall_mi.name = "Walls"
	add_child(wall_mi)
	water_mi = MeshInstance3D.new()
	water_mi.name = "Water"
	add_child(water_mi)
	props_root = Node3D.new()
	props_root.name = "Props"
	add_child(props_root)
	actors_root = Node3D.new()
	actors_root.name = "Actors"
	add_child(actors_root)
	canopy_root = Node3D.new()
	canopy_root.name = "Canopy"
	canopy_root.position.y = 44.0
	add_child(canopy_root)


func _ground_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ABArt.tile_atlas()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	return mat


func _rebuild_map() -> void:
	built_map = sim.map_index
	for child in props_root.get_children():
		props_root.remove_child(child)
		child.queue_free()
	for child in canopy_root.get_children():
		canopy_root.remove_child(child)
		child.queue_free()
	canopy_mats.clear()
	crystal_light = null

	_build_ground_mesh()
	_build_wall_mesh()
	_build_water_mesh()
	_build_props()
	_build_gates()
	_build_canopies()
	_rebuild_actors()


# --- Ground / walls / water ---------------------------------------------

func _build_ground_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d: Dictionary = sim.map_def()
	var w := int(d["w"])
	var h := int(d["h"])
	var tiles: Array = d["tiles"]
	var atlas_w := float(ABArt.TILE * ABArt.ATLAS_COLS)
	for ty in range(h):
		for tx in range(w):
			var id := int(tiles[ty * w + tx])
			if id == 6:
				continue
			var x0 := float(tx * TILE)
			var z0 := float(ty * TILE)
			var u0 := float(id * TILE) / atlas_w
			var du := float(TILE) / atlas_w
			_add_quad(st,
				Vector3(x0, 0, z0), Vector3(x0, 0, z0 + TILE), Vector3(x0 + TILE, 0, z0 + TILE), Vector3(x0 + TILE, 0, z0),
				Vector3.UP, Vector2(u0, 0), Vector2(u0, 1), Vector2(u0 + du, 1), Vector2(u0 + du, 0))
	var mesh := st.commit()
	ground_mi.mesh = mesh
	ground_mi.material_override = _ground_material()


func _build_water_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d: Dictionary = sim.map_def()
	var w := int(d["w"])
	var h := int(d["h"])
	var tiles: Array = d["tiles"]
	for ty in range(h):
		for tx in range(w):
			if int(tiles[ty * w + tx]) != 6:
				continue
			var x0 := float(tx * TILE)
			var z0 := float(ty * TILE)
			var uv0 := Vector2(x0 / 64.0, z0 / 64.0)
			var uv1 := Vector2((x0 + TILE) / 64.0, (z0 + TILE) / 64.0)
			_add_quad(st,
				Vector3(x0, 1.5, z0), Vector3(x0, 1.5, z0 + TILE), Vector3(x0 + TILE, 1.5, z0 + TILE), Vector3(x0 + TILE, 1.5, z0),
				Vector3.UP, uv0, Vector2(uv0.x, uv1.y), uv1, Vector2(uv1.x, uv0.y))
	var mesh := st.commit()
	water_mi.mesh = mesh
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	mat.shader = sh
	mat.set_shader_parameter("water_tex", ABArt.water_texture())
	water_mi.material_override = mat


func _build_wall_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var d: Dictionary = sim.map_def()
	var w := int(d["w"])
	var h := int(d["h"])
	var tiles: Array = d["tiles"]
	var style: Dictionary = _wall_style(sim.map_index)
	var height: float = style["height"]
	var side: Color = style["side"]
	var top: Color = style["top"]
	for ty in range(h):
		for tx in range(w):
			var id := int(tiles[ty * w + tx])
			if id != 1:
				continue
			var neighbors := [
				_tile_or_solid(tx, ty - 1, w, h, tiles), _tile_or_solid(tx, ty + 1, w, h, tiles),
				_tile_or_solid(tx - 1, ty, w, h, tiles), _tile_or_solid(tx + 1, ty, w, h, tiles),
			]
			var exposed := false
			for n in neighbors:
				if int(n) != 1:
					exposed = true
			if not exposed:
				continue
			var x0 := float(tx * TILE)
			var z0 := float(ty * TILE)
			var x1 := x0 + TILE
			var z1 := z0 + TILE
			# top
			_add_quad(st, Vector3(x0, height, z0), Vector3(x0, height, z1), Vector3(x1, height, z1), Vector3(x1, height, z0),
				Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, top)
			# -Z
			if int(neighbors[0]) != 1:
				_add_quad(st, Vector3(x1, 0, z0), Vector3(x0, 0, z0), Vector3(x0, height, z0), Vector3(x1, height, z0),
					Vector3(0, 0, -1), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, side)
			# +Z
			if int(neighbors[1]) != 1:
				_add_quad(st, Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, height, z1), Vector3(x0, height, z1),
					Vector3(0, 0, 1), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, side)
			# -X
			if int(neighbors[2]) != 1:
				_add_quad(st, Vector3(x0, 0, z1), Vector3(x0, 0, z0), Vector3(x0, height, z0), Vector3(x0, height, z1),
					Vector3(-1, 0, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, side)
			# +X
			if int(neighbors[3]) != 1:
				_add_quad(st, Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x1, height, z1), Vector3(x1, height, z0),
					Vector3(1, 0, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, side)
	var mesh := st.commit()
	wall_mi.mesh = mesh
	wall_mi.material_override = _flat_material(Color.WHITE)


func _tile_or_solid(tx: int, ty: int, w: int, h: int, tiles: Array) -> int:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "tile_or_solid", tx, ty, w, h, tiles)
	return _gd_tile_or_solid(tx, ty, w, h, tiles)


func _gd_tile_or_solid(tx: int, ty: int, w: int, h: int, tiles: Array) -> int:
	if tx < 0 or ty < 0 or tx >= w or ty >= h:
		return 1
	return int(tiles[ty * w + tx])


# --- Props ---------------------------------------------------------------

func _build_props() -> void:
	# Village houses (low-poly box + prism roof).
	if sim.map_index == 0:
		for spot in HOUSE_SPOTS:
			var base := Node3D.new()
			base.position = Vector3(spot.x * TILE + 8, 0, spot.y * TILE + 8)
			var walls := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(40, 24, 28)
			walls.mesh = box
			walls.position.y = 12
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color("#d8c49a")
			walls.material_override = wm
			base.add_child(walls)
			var roof := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(44, 14, 32)
			roof.mesh = prism
			roof.position.y = 24 + 7
			var rm := StandardMaterial3D.new()
			rm.albedo_color = Color("#8a3a34")
			roof.material_override = rm
			base.add_child(roof)
			props_root.add_child(base)

	# Portal rings at legacy portal rects.
	for p in sim.portals_on_map():
		var r: Array = p["rect"]
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 9
		torus.outer_radius = 13
		torus.rings = 12
		torus.ring_segments = 8
		ring.mesh = torus
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.position = Vector3(float(r[0]) + float(r[2]) * 0.5, 18, float(r[1]) + float(r[3]) * 0.5)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color("#37cdbc")
		pm.emission_enabled = true
		pm.emission = Color("#37cdbc")
		pm.emission_energy_multiplier = 2.0
		ring.material_override = pm
		props_root.add_child(ring)
		var inner := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(18, 30)
		inner.mesh = quad
		inner.position = ring.position
		var im := StandardMaterial3D.new()
		im.albedo_color = Color(0.22, 0.8, 0.74, 0.35)
		im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		im.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		inner.material_override = im
		props_root.add_child(inner)

	# Crystal landmark + one local OmniLight3D.
	for lm in sim.landmarks_on_map():
		if str(lm["kind"]) != "crystal":
			continue
		var c: Vector3 = Vector3(lm["center"].x, 0, lm["center"].y)
		var holder := Node3D.new()
		holder.position = c
		for i in range(2):
			var spike := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 6.0
			cone.height = 16.0
			cone.radial_segments = 4
			cone.rings = 1
			spike.mesh = cone
			spike.position.y = 8.0 + i * 9.0
			if i == 1:
				spike.rotation_degrees = Vector3(180, 45, 0)
			var cm := StandardMaterial3D.new()
			cm.albedo_color = Color("#59f0e2")
			cm.emission_enabled = true
			cm.emission = Color("#37cdbc")
			cm.emission_energy_multiplier = 2.5
			spike.material_override = cm
			holder.add_child(spike)
		crystal_light = OmniLight3D.new()
		crystal_light.light_color = Color("#59f0e2")
		crystal_light.light_energy = 1.4
		crystal_light.omni_range = 120.0
		crystal_light.position.y = 16
		holder.add_child(crystal_light)
		# Sprite glow fallback: unshaded materials ignore lights on low tier.
		var glow := MeshInstance3D.new()
		var gq := QuadMesh.new()
		gq.size = Vector2(96, 96)
		glow.mesh = gq
		glow.position.y = 14
		var gm := StandardMaterial3D.new()
		gm.albedo_texture = ABArt.light_gradient()
		gm.albedo_color = Color(0.35, 0.95, 0.9, 0.4)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		glow.material_override = gm
		holder.add_child(glow)
		props_root.add_child(holder)

	# Low-poly trees along the route (shared multimesh transforms).
	var trunk_mm := MultiMesh.new()
	trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
	var trunk := CylinderMesh.new()
	trunk.top_radius = 2.0
	trunk.bottom_radius = 3.0
	trunk.height = 18.0
	trunk.radial_segments = 5
	trunk.rings = 1
	trunk_mm.mesh = trunk
	trunk_mm.instance_count = CANOPY_SPOTS.size()
	var crown_mm := MultiMesh.new()
	crown_mm.transform_format = MultiMesh.TRANSFORM_3D
	var crown := SphereMesh.new()
	crown.radius = 14.0
	crown.height = 22.0
	crown.radial_segments = 6
	crown.rings = 4
	crown_mm.mesh = crown
	crown_mm.instance_count = CANOPY_SPOTS.size()
	for i in range(CANOPY_SPOTS.size()):
		var p := CANOPY_SPOTS[i]
		var jitter := _tree_jitter(i)
		var t := Transform3D(Basis.IDENTITY, Vector3(p.x + jitter.x, 9.0, p.y + jitter.y))
		trunk_mm.set_instance_transform(i, t)
		crown_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x + jitter.x, 24.0, p.y + jitter.y)))
	var trunk_mi := MultiMeshInstance3D.new()
	trunk_mi.multimesh = trunk_mm
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color("#5a3e24")
	trunk_mi.material_override = trunk_mat
	props_root.add_child(trunk_mi)
	var crown_mi := MultiMeshInstance3D.new()
	crown_mi.multimesh = crown_mm
	var crown_mat := StandardMaterial3D.new()
	crown_mat.albedo_color = Color("#2c5233")
	crown_mi.material_override = crown_mat
	props_root.add_child(crown_mi)


func _build_gates() -> void:
	gate_nodes.clear()
	for g in sim.gates_on_map():
		var rect: Rect2 = g["rect"]
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(rect.size.x, 32, 3)
		mi.mesh = box
		mi.position = Vector3(rect.position.x + rect.size.x * 0.5, 16, rect.position.y + rect.size.y * 0.5)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#6a4a2a")
		mi.material_override = mat
		props_root.add_child(mi)
		gate_nodes[str(g["stable_id"])] = mi
		mi.visible = not bool(g["open"])


func _build_canopies() -> void:
	for pos in CANOPY_SPOTS:
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(48, 32)
		plane.mesh = pm
		plane.position = Vector3(pos.x, 0, pos.y)
		plane.rotation_degrees = Vector3(-90, 0, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ABArt.canopy_texture()
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		plane.material_override = mat
		canopy_root.add_child(plane)
		canopy_mats.append(mat)


# --- Actors --------------------------------------------------------------

func _rebuild_actors() -> void:
	for child in actors_root.get_children():
		child.queue_free()
	actor_nodes.clear()
	for a in sim.actors_on_map():
		var node := Node3D.new()
		node.name = str(a["stable_id"]).replace(":", "_")
		var center: Vector2 = a["center"]
		node.position = Vector3(center.x, 0, center.y + 8.0)
		var spr := Sprite3D.new()
		match str(a["sprite"]):
			"npc":
				spr.texture = ABArt.npc_texture(int(a["variant"]))
			"enemy":
				spr.texture = ABArt.enemy_texture()
			_:
				spr.texture = ABArt.trainer_texture()
		_configure_sprite(spr)
		node.add_child(spr)
		node.add_child(_make_shadow())
		actors_root.add_child(node)
		actor_nodes[str(a["stable_id"])] = node


func _configure_sprite(spr: Sprite3D) -> void:
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.pixel_size = 1.0
	spr.shaded = false
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	# 3D is Y-up: +8 lifts the 16px sprite so its bottom sits on the anchor.
	spr.offset = Vector2(0, 8)


func _make_shadow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(16, 6)
	mi.mesh = quad
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	return mi


func _build_player() -> void:
	var node := Node3D.new()
	node.name = "Player3D"
	player_sprite = Sprite3D.new()
	player_sprite.texture = ABArt.player_texture()
	_configure_sprite(player_sprite)
	node.add_child(player_sprite)
	node.add_child(_make_shadow())
	actors_root.add_child(node)
	player_node = node


# --- Camera / frame ------------------------------------------------------

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ORTHO_SIZE
	camera.near = 0.1
	camera.far = 4000.0
	camera.rotation_degrees = Vector3(-TILT_DEG, 0, 0)
	add_child(camera)


func sync(delta: float) -> void:
	if built_map != sim.map_index:
		_rebuild_map()
	var c: Vector2 = sim.center()
	if player_node != null:
		player_node.position = Vector3(c.x, 0, c.y + 8.0)
	if camera != null:
		var target: Vector2 = sim.camera_target()
		camera.position = _camera_position(target, TILT_DEG, CAM_DIST)
	for mat in canopy_mats:
		var idx := canopy_mats.find(mat)
		var near := _canopy_near(CANOPY_SPOTS[idx], c)
		var target_alpha := _canopy_target_alpha(near)
		mat.albedo_color.a = _fade_alpha(mat.albedo_color.a, target_alpha, delta)
	if crystal_light != null:
		crystal_light.light_energy = 1.3 + sin(Time.get_ticks_msec() * 0.002) * 0.15
	for g in sim.gates_on_map():
		var gn: MeshInstance3D = gate_nodes.get(str(g["stable_id"]))
		if gn != null:
			gn.visible = not bool(g["open"])


func stats() -> Dictionary:
	return {
		"renderer": "B-ortho-3d",
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"nodes": _count_nodes(self),
		"canopies": canopy_mats.size(),
	}


func _count_nodes(n: Node) -> int:
	var total := 1
	for ch in n.get_children():
		total += _count_nodes(ch)
	return total


# --- Mesh helpers --------------------------------------------------------

func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, color: Color = Color.WHITE) -> void:
	# Godot treats clockwise winding (seen from the front) as front-facing, so
	# emit p0,p2,p1 / p0,p3,p2 for an outward normal computed p0,p1,p2 / p0,p2,p3.
	st.set_normal(normal)
	st.set_color(color)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv3)
	st.add_vertex(p3)
	st.set_uv(uv2)
	st.add_vertex(p2)


## --- Helper Rust (VvRenderer3D) dengan fallback GDScript ---


func _camera_position(target: Vector2, tilt_deg: float, cam_dist: float) -> Vector3:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "camera_position", target, tilt_deg, cam_dist)
	return _gd_camera_position(target, tilt_deg, cam_dist)


func _tree_jitter(index: int) -> Vector2:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "tree_jitter", index)
	return _gd_tree_jitter(index)


func _canopy_near(target: Vector2, center: Vector2) -> bool:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "canopy_near", target, center)
	return _gd_canopy_near(target, center)


func _canopy_target_alpha(near: bool) -> float:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "canopy_target_alpha", near)
	return _gd_canopy_target_alpha(near)


func _fade_alpha(current: float, target: float, delta: float) -> float:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "fade_alpha", current, target, delta)
	return _gd_fade_alpha(current, target, delta)


func _wall_style(map_index: int) -> Dictionary:
	if ClassDB.class_exists("VvRenderer3D"):
		return ClassDB.class_call_static("VvRenderer3D", "wall_style", map_index)
	return _gd_wall_style(map_index)


func _gd_camera_position(target: Vector2, tilt_deg: float, cam_dist: float) -> Vector3:
	var rad := deg_to_rad(tilt_deg)
	return Vector3(target.x, sin(rad) * cam_dist, target.y + cos(rad) * cam_dist)


func _gd_tree_jitter(index: int) -> Vector2:
	return Vector2(sin(float(index) * 12.9) * 10.0, cos(float(index) * 7.7) * 8.0)


func _gd_canopy_near(target: Vector2, center: Vector2) -> bool:
	return absf(target.x - center.x) < 40.0 and absf(target.y - (center.y - 8)) < 32.0


func _gd_canopy_target_alpha(near: bool) -> float:
	return 0.30 if near else 1.0


func _gd_fade_alpha(current: float, target: float, delta: float) -> float:
	return lerpf(current, target, clampf(delta * 8.0, 0.0, 1.0))


func _gd_wall_style(map_index: int) -> Dictionary:
	var is_village: bool = int(map_index) == 0
	return {
		"height": 22.0 if is_village else 26.0,
		"side": Color("#a8906a") if is_village else Color("#243f2a"),
		"top": Color("#8a3a34") if is_village else Color("#35603c"),
	}
