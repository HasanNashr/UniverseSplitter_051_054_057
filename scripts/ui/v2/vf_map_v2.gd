class_name VfMapV2
extends VBoxContainer
## Vector Flow V2 map page.
##
## Uses the legacy region topology and minimap with live RpgSession data.
##
## Port ke Rust (gdext): VvVfMapV2 memegang keputusan murni (wilayah
## dikunjungi, status eksplorasi, resize rute, baris detail, pencarian entri
## jurnal). Node, gambar rute, dan pembacaan RpgSession tetap di sini;
## fallback ke implementasi asli (_gd) bila ekstensi tidak dimuat.

const WorldPages = preload("res://scripts/ui/vf_pages_world.gd")
const RustBridge = preload("res://core/rust_bridge.gd")

@export_range(120, 300) var compact_route_height := 174
@export_range(280, 760) var route_label_breakpoint := 520
@export_range(20, 44) var chip_minimum_height := 24

var rpg: RpgSession
var data: VfData
var _route_map: Control
var _route_height := 0.0
var _region_detail: BoxContainer
var _preview_slot: Control
var _preview: TextureRect
var _chips: HFlowContainer
var _name: Label
var _detail: Label
var _selected := 0


func _ready() -> void:
	rpg = RpgSession.shared()
	data = VfData.shared()
	_selected = rpg.stage.map_id
	_route_map = get_node_or_null("RouteSlot") as Control
	if _route_map != null:
		_route_height = _route_map.custom_minimum_size.y
		_route_map.draw.connect(_draw_routes)
		_route_map.resized.connect(_resize_routes)
	_region_detail = get_node_or_null("RegionDetail") as BoxContainer
	_preview_slot = get_node_or_null("RegionDetail/PreviewSlot") as Control
	if _preview_slot != null:
		_preview = WorldPages.MapPreview.new()
		_preview.custom_minimum_size = Vector2.ZERO
		_preview_slot.add_child(_preview)
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips = get_node_or_null("Chips") as HFlowContainer
	_name = get_node_or_null("RegionDetail/RegionOverview/Name") as Label
	_detail = get_node_or_null("RegionDetail/RegionOverview/Detail") as Label
	if _chips != null:
		for i in rpg.catalog.map_count():
			var chip := Button.new()
			chip.name = "MapChip%d" % i
			chip.text = "%d  %s" % [i + 1, rpg.catalog.map_name(i)]
			chip.toggle_mode = true
			chip.theme_type_variation = &"VfChoice"
			chip.custom_minimum_size.y = chip_minimum_height
			chip.add_theme_font_size_override("font_size", 14)
			var index := i
			chip.pressed.connect(func() -> void:
				_selected = index
				refresh()
			)
			chip.set_meta("vf_map", i)
			_chips.add_child(chip)
	refresh()


func refresh() -> void:
	if _preview == null:
		return
	if _chips != null:
		for child in _chips.get_children():
			if child is Button and child.has_meta("vf_map"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_map")) == _selected)
	var info := data.map_info(_selected)
	var entry: Dictionary
	if _rust_available():
		entry = ClassDB.class_call_static("VvVfMapV2", "entry_for", RustBridge.plain(rpg.journal.map_entries(rpg.stage)), _selected)
	else:
		entry = _entry_for(_selected)
	if _rust_available():
		_name.text = str(ClassDB.class_call_static("VvVfMapV2", "name_text", info.get("name", "?"), _exploration_status(_selected)))
	else:
		_name.text = "%s  ·  %s" % [info.get("name", "?"), _exploration_status(_selected)]
	if _route_map != null:
		_route_map.queue_redraw()
	var visited := _is_discovered(_selected)
	_preview_slot.visible = visited
	if visited:
		_preview.set_map(info, rpg.stage.crate_tile(_selected), rpg.position if _selected == rpg.stage.map_id else Vector2(-1, -1))
		_detail.text = _detail_line(entry, true)
	else:
		_detail.text = _detail_line(entry, false)


func _is_discovered(region: int) -> bool:
	if _rust_available():
		return bool(ClassDB.class_call_static("VvVfMapV2", "is_discovered", region, rpg.stage.map_id, RustBridge.plain(rpg.journal.discovered_maps)))
	var explored := rpg.journal.discovered_maps
	return region == rpg.stage.map_id or (region < explored.size() and bool(explored[region]))


func _exploration_status(region: int) -> String:
	if _rust_available():
		return str(ClassDB.class_call_static("VvVfMapV2", "exploration_status", region, rpg.stage.map_id, RustBridge.plain(rpg.journal.discovered_maps)))
	if region == rpg.stage.map_id:
		return "Lokasi saat ini"
	return "Dikunjungi" if _is_discovered(region) else "Belum dikunjungi"


func _resize_routes() -> void:
	var state: Dictionary
	if _rust_available():
		state = ClassDB.class_call_static("VvVfMapV2", "resize_state", _route_map.size.x, route_label_breakpoint, compact_route_height, _route_height)
	else:
		state = _gd_resize_state()
	_route_map.custom_minimum_size.y = float(state["min_height"])
	if _region_detail != null:
		_region_detail.vertical = bool(state["compact"])
	_route_map.queue_redraw()


func _draw_routes() -> void:
	var dimensions := _route_map.size
	if rpg == null or dimensions.x < 1 or dimensions.y < 1:
		return
	var positions := WorldPages.RegionMap.POS
	for link in WorldPages.RegionMap.LINKS:
		var start: int = link[0]
		var finish: int = link[1]
		var traveled := _is_discovered(start) and _is_discovered(finish)
		var from: Vector2 = positions[start] * dimensions
		var to: Vector2 = positions[finish] * dimensions
		var color := VfTheme.TEAL if traveled else Color(VfTheme.MUTED, 0.48)
		if traveled:
			_route_map.draw_line(from, to, color, 2, true)
		else:
			_route_map.draw_dashed_line(from, to, color, 1, 5, true, true)
	var font := get_theme_default_font()
	var show_names := dimensions.x >= route_label_breakpoint
	for region in positions.size():
		var at: Vector2 = positions[region] * dimensions
		var current := region == rpg.stage.map_id
		var color := VfTheme.TEAL if _is_discovered(region) else VfTheme.MUTED
		if region == _selected:
			_route_map.draw_arc(at, 12, 0, TAU, 32, VfTheme.GOLD, 2, true)
		if current:
			var points := PackedVector2Array([
				at + Vector2(0, -7), at + Vector2(7, 0), at + Vector2(0, 7), at + Vector2(-7, 0),
			])
			_route_map.draw_colored_polygon(points, VfTheme.IVORY)
		else:
			_route_map.draw_circle(at, 5, color, _is_discovered(region), 1.5, true)
		var caption := str(WorldPages.RegionMap.NAMES[region]) if show_names else str(region + 1)
		var width := 82 if show_names else 20
		var caption_color := VfTheme.GOLD if region == _selected else color
		_route_map.draw_string(font, at + Vector2(-width * 0.5, 27), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 14, caption_color)


func _entry_for(map: int) -> Dictionary:
	for entry in rpg.journal.map_entries(rpg.stage):
		if int(entry["index"]) == map:
			return entry
	return {}


## --- Jembatan Rust + implementasi GDScript asli (fallback) ---


func _rust_available() -> bool:
	return ClassDB.class_exists("VvVfMapV2")


func _detail_line(entry: Dictionary, visited: bool) -> String:
	if _rust_available():
		return str(ClassDB.class_call_static("VvVfMapV2", "detail_text", entry, visited))
	if visited:
		return "Musuh dikalahkan %d/%d  ·  Pengawas %d/%d" % [
			int(entry.get("enemies_cleared", 0)), int(entry.get("enemies_total", 0)),
			int(entry.get("trainers_cleared", 0)), int(entry.get("trainers_total", 0)),
		]
	return "Pratinjau lokal terbuka setelah wilayah dikunjungi."


func _gd_resize_state() -> Dictionary:
	var compact := _route_map.size.x < route_label_breakpoint
	return {
		"compact": compact,
		"min_height": minf(compact_route_height, _route_height) if compact else _route_height,
	}
