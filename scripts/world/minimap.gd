extends Control
## Minimap for the Phase 4 HUD.
##
## One pixel per map tile, coloured with the legacy minimap encoding
## ({1: 1, 6: 2, other: 0} from maps.json collision rules): ground, solid wall
## and water. Entity markers (portal/NPC/chest/gate) and the player dot are
## drawn on top; the base texture is rebuilt only when the region changes.
##
## Port ke Rust (gdext): skala sel dan pusat entitas dihitung VvMinimap bila
## ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_). Konstanta warna, tekstur dan draw call tetap di sini.

const TILE := 16
const COL_GROUND := Color("#2a3c2e")
const COL_WALL := Color("#101c12")
const COL_WATER := Color("#2a5a8a")
const COL_PORTAL := Color("#4acaba")
const COL_NPC := Color("#d8b478")
const COL_CHEST := Color("#e09a4a")
const COL_GATE := Color("#d05050")
const COL_ENEMY := Color("#c05080")
const COL_TRAINER := Color("#d07040")
const COL_CRATE := Color("#c8a050")
const COL_PLAYER := Color("#f1e9d8")
const COL_FRAME := Color("#d8b478")

# --- Editable tuning (inspector) -----------------------------------------

@export_group("Minimap")
## Pixels per map tile: preferred scale, its pixel budget, and the compact cap.
@export var default_cell_scale := 2.0
@export var max_display_px := 180.0
@export var compact_display_px := 92.0

var defs: RefCounted
var state: RefCounted
var controller: Object
var map_index := -1
var _texture: ImageTexture
var _cell_scale := 2.0
var _compact := false


func setup(p_defs: RefCounted) -> void:
	defs = p_defs
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_map(index: int) -> void:
	if index == map_index:
		return
	map_index = index
	_rebuild()


func _rebuild() -> void:
	var tiles: Vector2i = defs.map_size_tiles(map_index)
	var tiles_max := maxi(tiles.x, tiles.y)
	_cell_scale = _cell_scale_for(tiles_max)
	var img := Image.create(tiles.x, tiles.y, false, Image.FORMAT_RGBA8)
	for y in range(tiles.y):
		for x in range(tiles.x):
			var enc: int = defs.minimap_value(defs.tile_at(map_index, x, y))
			var c := COL_GROUND
			if enc == 1:
				c = COL_WALL
			elif enc == 2:
				c = COL_WATER
			img.set_pixel(x, y, c)
	_texture = ImageTexture.create_from_image(img)
	custom_minimum_size = _display_size(tiles)
	size = custom_minimum_size
	queue_redraw()


func set_compact(enabled: bool) -> void:
	if _compact == enabled:
		return
	_compact = enabled
	if map_index >= 0:
		_rebuild()


func refresh(p_state: RefCounted, p_controller: Object = null) -> void:
	state = p_state
	controller = p_controller
	if state.map_index != map_index:
		set_map(state.map_index)
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var s := Vector2(float(_cell_scale), float(_cell_scale))
	var base := Vector2(_texture.get_size()) * s
	draw_texture_rect(_texture, Rect2(Vector2.ZERO, base), false)
	draw_rect(Rect2(Vector2.ZERO, base), COL_FRAME, false, 1.0)
	for p in defs.portals_on(map_index):
		var t: Array = p["center_tile"]
		_marker(Vector2(float(t[0]), float(t[1])), COL_PORTAL, s)
	for n in defs.npcs_on(map_index):
		var c := _center_of(n)
		_marker(c / TILE - Vector2(0.5, 0.5), COL_NPC, s)
	for ch in defs.chests_on(map_index):
		if state != null and state.chest_taken.has(str(ch["stable_id"])):
			continue
		var c := _center_of(ch)
		_marker(c / TILE - Vector2(0.5, 0.5), COL_CHEST, s)
	for g in defs.gates_on(map_index):
		var open: bool = defs.gate_open(g, state.flags) if controller == null else controller.gate_open(g)
		if open:
			continue
		var r: Array = g["rect_px"]
		_marker(Vector2(float(r[0]) / TILE, float(r[1]) / TILE), COL_GATE, s)
	for en in defs.enemies_on(map_index):
		if controller != null and not controller.director.enemy_spawn_allowed(en):
			continue
		var c := _center_of(en)
		_marker(c / TILE - Vector2(0.5, 0.5), COL_ENEMY, s)
	for tr in defs.trainers_on(map_index):
		if controller != null and not controller.director.trainer_spawn_allowed(tr):
			continue
		var center: Vector2 = controller.trainer_position(tr) if controller != null else _center_of(tr)
		_marker(center / TILE - Vector2(0.5, 0.5), COL_TRAINER, s)
	if not defs.crates_on(map_index).is_empty():
		var ct: Vector2i = state.crate_tile(map_index)
		_marker(Vector2(float(ct.x), float(ct.y)), COL_CRATE, s)
	if state != null:
		var pt: Vector2 = (state.player_pos + Vector2(8, 8)) / TILE
		var dot := Rect2((pt - Vector2(1, 1)) * s, s * 2.0)
		draw_rect(dot, Color(0, 0, 0, 0.8), true)
		draw_rect(dot.grow(-0.5), COL_PLAYER, true)


func _marker(tile: Vector2, color: Color, s: Vector2) -> void:
	draw_rect(Rect2(tile * s, s), color, true)


func _center_of(rec: Dictionary) -> Vector2:
	if ClassDB.class_exists("VvMinimap"):
		return ClassDB.class_call_static("VvMinimap", "center_of", rec, TILE)
	return _gd_center_of(rec)


func _cell_scale_for(tiles_max: int) -> float:
	if ClassDB.class_exists("VvMinimap"):
		return ClassDB.class_call_static("VvMinimap", "cell_scale", tiles_max, default_cell_scale, max_display_px, compact_display_px, _compact)
	return _gd_cell_scale(tiles_max)


func _display_size(tiles: Vector2i) -> Vector2:
	if ClassDB.class_exists("VvMinimap"):
		return ClassDB.class_call_static("VvMinimap", "display_size", tiles, _cell_scale)
	return Vector2(tiles) * float(_cell_scale)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_cell_scale(tiles_max: int) -> float:
	var preferred := default_cell_scale if tiles_max * default_cell_scale <= max_display_px else 1.0
	return minf(1.0, compact_display_px / tiles_max) if _compact else preferred


func _gd_center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * TILE + 8.0, float(t[1]) * TILE + 8.0)
	return Vector2.ZERO
