extends Control
## Region tiles are cached separately from live navigation markers.

const TILE_PX := 16.0

@export var desktop_size := Vector2(168, 100)
@export var compact_size := Vector2(103, 76)
@export var narrow_size := Vector2(74, 61)
@export var walkable_color := Color("#3d6154")
@export var solid_color := Color("#0a161c")
@export var water_color := Color("#2f7591")
@export var exit_color := Color("#63e6d4")
@export var npc_color := Color("#d3e8e3")
@export var objective_color := Color("#f0c274")
@export var player_color := Color("#fff6e3")
## Dark halo under every marker so it stays readable on any terrain tone.
@export var marker_shade := Color(0.015, 0.04, 0.06, 0.9)

@onready var _terrain: TextureRect = $Terrain
@onready var _markers: Control = $Markers
var _defs: RefCounted
var _map_index := -1
var _tiles := Vector2i.ZERO
var _player := Vector2.ZERO
var _facing := Vector2.DOWN
var _objective := Vector2.INF
var _exits := PackedVector2Array()
var _npcs := PackedVector2Array()
var _discovery := Vector2i.ZERO
var _scale_factor := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	_markers.draw.connect(_draw_markers)
	resized.connect(_sync_terrain)
	_sync_terrain()


func setup(definitions: RefCounted) -> void:
	_defs = definitions


func set_compact(compact: bool, narrow := false) -> void:
	custom_minimum_size = narrow_size if narrow else (compact_size if compact else desktop_size)


func refresh(state: RefCounted, objective: Dictionary, player_center: Vector2) -> void:
	if _defs == null:
		return
	var map_changed := _map_index != int(state.map_index)
	if map_changed:
		_map_index = state.map_index
		_rebuild_terrain()
	var discovery := Vector2i(state.visited.hash(), state.talked.hash())
	var markers_changed := map_changed or discovery != _discovery
	if markers_changed:
		_discovery = discovery
		_refresh_discoveries(state)
	var facing: Vector2 = state.facing
	var objective_px := Vector2.INF
	if int(objective.get("map", -1)) == _map_index and not str(objective.get("label", "")).is_empty():
		objective_px = objective.get("pos", Vector2.INF)
	if markers_changed or _player != player_center or _facing != facing or _objective != objective_px:
		_player = player_center
		_facing = facing
		_objective = objective_px
		_markers.queue_redraw()


func _rebuild_terrain() -> void:
	_tiles = _defs.map_size_tiles(_map_index)
	if _tiles.x <= 0 or _tiles.y <= 0:
		_terrain.texture = null
		return
	var image := Image.create(_tiles.x, _tiles.y, false, Image.FORMAT_RGB8)
	for y in _tiles.y:
		for x in _tiles.x:
			var tile: int = _defs.tile_at(_map_index, x, y)
			var color := walkable_color
			if _defs.minimap_value(tile) == 2:
				color = water_color
			elif _defs.is_solid_tile(_map_index, x, y):
				color = solid_color
			image.set_pixel(x, y, color)
	_terrain.texture = ImageTexture.create_from_image(image)
	_sync_terrain()


## Whole pixels per tile when the map fits at 1:1 or larger; otherwise the
## exact fit scale (a 160x160-tile region in a 168x100 panel needs 0.625) so
## the player marker is never pushed outside the panel. Nearest filtering is
## only used when a tile is at least one pixel.
func _sync_terrain() -> void:
	if _terrain == null:
		return
	if _tiles.x <= 0 or _tiles.y <= 0 or size.x <= 0 or size.y <= 0:
		return
	var fit := minf(size.x / _tiles.x, size.y / _tiles.y)
	_scale_factor = floorf(fit) if fit >= 1.0 else fit
	var map_size := Vector2(_tiles) * _scale_factor
	_offset = ((size - map_size) * 0.5).round()
	_terrain.position = _offset
	_terrain.size = map_size
	_terrain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _scale_factor >= 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR
	_markers.queue_redraw()


func _refresh_discoveries(state: RefCounted) -> void:
	_exits.clear()
	_npcs.clear()
	for portal: Dictionary in _defs.portals_on(_map_index):
		if state.visited.has(int(portal["target_map"])):
			var rect: Array = portal["rect"]
			_exits.append(Vector2(float(rect[0]) + float(rect[2]) * 0.5, float(rect[1]) + float(rect[3]) * 0.5))
	for npc: Dictionary in _defs.npcs_on(_map_index):
		if not state.was_talked(str(npc["stable_id"])):
			continue
		if npc.has("center"):
			var center: Array = npc["center"]
			_npcs.append(Vector2(float(center[0]), float(center[1])))
		elif npc.has("tile"):
			var tile: Array = npc["tile"]
			_npcs.append((Vector2(float(tile[0]), float(tile[1])) + Vector2(0.5, 0.5)) * TILE_PX)


func _draw_markers() -> void:
	if _tiles.x <= 0 or _tiles.y <= 0:
		return
	var scale_factor := _scale_factor
	var map_size := Vector2(_tiles) * scale_factor
	var offset := _offset
	_markers.draw_rect(Rect2(offset, map_size), Color("#9dc0b8"), false, 1.0)
	var pixels_to_ui := scale_factor / TILE_PX
	for exit: Vector2 in _exits:
		var point := offset + exit * pixels_to_ui
		_markers.draw_colored_polygon(PackedVector2Array([
			point + Vector2(0, -4), point + Vector2(4, 0),
			point + Vector2(0, 4), point + Vector2(-4, 0),
		]), marker_shade)
		_markers.draw_colored_polygon(PackedVector2Array([
			point + Vector2(0, -3), point + Vector2(3, 0),
			point + Vector2(0, 3), point + Vector2(-3, 0),
		]), exit_color)
	for npc: Vector2 in _npcs:
		var point := offset + npc * pixels_to_ui
		_markers.draw_circle(point, 3.0, marker_shade, true, -1.0, true)
		_markers.draw_circle(point, 2.1, npc_color, true, -1.0, true)
	if _objective.is_finite():
		var point := offset + _objective * pixels_to_ui
		_markers.draw_circle(point, 5.0, marker_shade, true, -1.0, true)
		_markers.draw_circle(point, 4.0, objective_color, false, 1.7, true)
	var marker := offset + _player * pixels_to_ui
	var direction := _facing.normalized()
	var wing := direction.orthogonal()
	_markers.draw_circle(marker, 5.0, Color(marker_shade, 0.55), true, -1.0, true)
	var arrow := PackedVector2Array([
		marker + direction * 7.5,
		marker - direction * 3.8 + wing * 4.6,
		marker - direction * 3.8 - wing * 4.6,
	])
	_markers.draw_colored_polygon(arrow, player_color)
	arrow.append(arrow[0])
	_markers.draw_polyline(arrow, Color("#081720"), 1.4, true)
