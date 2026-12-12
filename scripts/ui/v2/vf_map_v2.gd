class_name VfMapV2
extends VBoxContainer
## Vector Flow V2 map page.
##
## Reuses the existing self-contained controls from the legacy module
## (`VfPagesWorld.RegionMap` for the region graph and `MapPreview` for the
## baked minimap) inside a new V2 composition, with the same RpgSession data.

const WorldPages = preload("res://scripts/ui/vf_pages_world.gd")

var rpg: RpgSession
var data: VfData
var _route_map: Control
var _preview: TextureRect
var _chips: HFlowContainer
var _name: Label
var _detail: Label
var _selected := 0


func _ready() -> void:
	rpg = RpgSession.shared()
	data = VfData.shared()
	_selected = rpg.stage.map_id
	var route_slot := get_node_or_null("RouteSlot") as Control
	if route_slot != null:
		_route_map = WorldPages.RegionMap.new()
		route_slot.add_child(_route_map)
		# A plain Control parent does not lay children out: pin it to the slot.
		_route_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var preview_slot := get_node_or_null("PreviewSlot") as Control
	if preview_slot != null:
		_preview = WorldPages.MapPreview.new()
		_preview.custom_minimum_size = Vector2(0, 190)
		preview_slot.add_child(_preview)
		_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chips = get_node_or_null("Chips") as HFlowContainer
	_name = get_node_or_null("Name") as Label
	_detail = get_node_or_null("Detail") as Label
	if _chips != null:
		for i in rpg.catalog.map_count():
			var chip := Button.new()
			chip.text = rpg.catalog.map_name(i)
			chip.toggle_mode = true
			chip.add_theme_font_size_override("font_size", 14)
			var quiet := StyleBoxFlat.new()
			quiet.bg_color = Color(0.0392157, 0.109804, 0.164706, 0.5)
			quiet.content_margin_left = 10
			quiet.content_margin_right = 10
			quiet.border_width_bottom = 1
			quiet.border_color = Color(0.215686, 0.803922, 0.737255, 0.25)
			var active := quiet.duplicate() as StyleBoxFlat
			active.bg_color = Color(0.215686, 0.803922, 0.737255, 0.16)
			active.border_width_bottom = 2
			active.border_color = Color(0.215686, 0.803922, 0.737255, 1)
			chip.add_theme_stylebox_override("normal", quiet)
			chip.add_theme_stylebox_override("hover", quiet)
			chip.add_theme_stylebox_override("pressed", active)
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
	var entry: Dictionary = _entry_for(_selected)
	_name.text = "%s · peta %d · %s" % [info.get("name", "?"), _selected, "dikunjungi" if bool(entry.get("discovered", false)) else "belum dikunjungi"]
	if _route_map != null:
		_route_map.current = rpg.stage.map_id
		_route_map.selected = _selected
		_route_map.discovered = rpg.journal.discovered_maps.duplicate()
		_route_map.queue_redraw()
	var visited := bool(entry.get("discovered", false)) or _selected == rpg.stage.map_id
	if visited:
		_preview.set_map(info, rpg.stage.crate_tile(_selected), rpg.position if _selected == rpg.stage.map_id else Vector2(-1, -1))
		_preview.show()
		_detail.text = "Musuh dikalahkan %d/%d · Pengawas %d/%d · %s" % [
			int(entry.get("enemies_cleared", 0)), int(entry.get("enemies_total", 0)),
			int(entry.get("trainers_cleared", 0)), int(entry.get("trainers_total", 0)),
			"Lokasi saat ini" if _selected == rpg.stage.map_id else "Wilayah pernah dijelajahi",
		]
	else:
		_preview.hide()
		_detail.text = "Wilayah belum dijelajahi. Ikuti jalur dan petunjuk di dunia untuk membuka peta."


func _entry_for(map: int) -> Dictionary:
	for entry in rpg.journal.map_entries(rpg.stage):
		if int(entry["index"]) == map:
			return entry
	return {}
