class_name VfPagesWorld
extends RefCounted
## Jurnal, Peta and Regu: world-facing pages driven by RpgSession. The
## journal shows quests, puzzle progress and the bestiary; the map shows
## discovery plus cleared enemies and the crate position; the party page
## shows effective stats, equipment, talisman and the real skill list.


class MapPreview:
	extends TextureRect

	var _texture: ImageTexture

	func _init() -> void:
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 200)

	func set_map(info: Dictionary, crate_tile: Vector2i = Vector2i(-1, -1), player: Vector2 = Vector2(-1,-1)) -> void:
		var w := int(info.get("w", 0))
		var h := int(info.get("h", 0))
		var tiles: Array = info.get("tiles", [])
		if w <= 0 or h <= 0 or tiles.is_empty():
			texture = null
			return
		var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			for x in w:
				var index := y * w + x
				var tile := int(tiles[index]) if index < tiles.size() else 1
				image.set_pixel(x, y, _tile_color(tile))
		if crate_tile.x >= 0 and crate_tile.y >= 0:
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var px := clampi(crate_tile.x + dx, 0, w - 1)
					var py := clampi(crate_tile.y + dy, 0, h - 1)
					image.set_pixel(px, py, Color("#e0b050") if dx == 0 and dy == 0 else Color("#8a7a52"))
		var spawn: Array = info.get("spawn", [0.0, 0.0])
		var anchor := player if player.x >= 0 and player.y >= 0 else Vector2(float(spawn[0]), float(spawn[1]))
		var sx := clampi(int(anchor.x / 16.0), 0, w - 1)
		var sy := clampi(int(anchor.y / 16.0), 0, h - 1)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var px := clampi(sx + dx, 0, w - 1)
				var py := clampi(sy + dy, 0, h - 1)
				image.set_pixel(px, py, VfTheme.GOLD if dx == 0 and dy == 0 else VfTheme.IVORY)
		_texture = ImageTexture.create_from_image(image)
		texture = _texture
		tooltip_text = "%s · %d x %d petak" % [info.get("name", ""), w, h]

	static func _tile_color(tile: int) -> Color:
		match tile:
			0: return Color("#1d4a3f")
			1: return Color("#0b1b26")
			2: return Color("#7fb6c9")
			3: return Color("#2f6d78")
			4: return Color("#2a5c46")
			5: return Color("#6b5636")
			6: return Color("#1b4a6b")
			7: return Color("#3c6b4c")
			8: return Color("#4a4557")
			9: return Color("#6d4a3a")
			10: return Color("#50606a")
			11: return Color("#8a7a52")
			_: return Color("#22343f")


class JournalPage:
	extends VfPage

	const LAYOUT := preload("res://scenes/ui/pages/JournalPage.tscn")

	var _main_title: Label
	var _main_text: Label
	var _side_title: Label
	var _side_text: Label
	var _puzzle_rows: VBoxContainer
	var _bestiary_rows: VBoxContainer
	var _discovery: Label
	var _layout: VBoxContainer

	func page_title() -> String:
		return "Jurnal"

	func build() -> void:
		_layout = LAYOUT.instantiate() as VBoxContainer
		add_child(_layout)
		bind_layout(_layout)
		add_head("journal", "Jurnal", "Misi, teka-teki, dan bestiary.")
		var body := add_scroll_body()
		_main_title = body.get_node("MainCard/MainBox/MainTitle") as Label
		_main_text = body.get_node("MainCard/MainBox/MainText") as Label
		_side_title = body.get_node("SideCard/SideBox/SideTitle") as Label
		_side_text = body.get_node("SideCard/SideBox/SideText") as Label
		_puzzle_rows = body.get_node("PuzzleRows") as VBoxContainer
		_bestiary_rows = body.get_node("BestiaryRows") as VBoxContainer
		_discovery = body.get_node("Discovery") as Label

	## The scene root owns the gap between head and body, so mirror the page's
	## compact separation onto it (VfPage.set_compact only changes the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _layout != null:
			_layout.add_theme_constant_override("separation", 6 if compact else 10)

	## Player-facing label for the legacy side-quest stage ids.
	func _side_stage_label(stage: String) -> String:
		const LABELS := {
			"none": "belum aktif",
			"active": "aktif",
			"boss_down": "bos tumbang",
			"done": "selesai",
		}
		return str(LABELS.get(stage, stage))

	func refresh() -> void:
		if _main_text == null:
			return
		var main: Dictionary = rpg.journal.main_quest(rpg.stage)
		_main_title.text = str(main["title"])
		_main_text.text = str(main["text"])
		_main_text.add_theme_color_override("font_color", VfTheme.TEAL if bool(main["done"]) else VfTheme.GOLD)
		var side: Dictionary = rpg.journal.side_quest(rpg.stage)
		_side_title.text = "%s · tahap %s" % [side["title"], _side_stage_label(str(side["stage_label"]))]
		_side_text.text = str(side["text"])
		for child in _puzzle_rows.get_children():
			_puzzle_rows.remove_child(child)
			child.queue_free()
		for puzzle in rpg.journal.puzzles(rpg.stage):
			var card := VfWidgets.card(Color("#0b1d2ccc"))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 8)
			head.add_child(VfWidgets.label(str(puzzle["title"]), 16, VfTheme.TEAL))
			var progress := VfWidgets.label(str(puzzle["progress"]), 12, VfTheme.GOLD)
			progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			head.add_child(progress)
			box.add_child(head)
			box.add_child(VfWidgets.wrapped(str(puzzle["detail"]), 13, VfTheme.MUTED))
			card.add_child(box)
			_puzzle_rows.add_child(card)
		for child in _bestiary_rows.get_children():
			_bestiary_rows.remove_child(child)
			child.queue_free()
		for entry in rpg.journal.bestiary_entries():
			var defeated := int(entry["defeated"])
			var color := VfTheme.TEAL if defeated > 0 else VfTheme.MUTED
			var text := "%s · dilihat %d/%d · dikalahkan %d · HP %d-%d · %s" % [
				entry["name"], entry["seen"], entry["total"], defeated, entry["hp_min"], entry["hp_max"],
				", ".join(PackedStringArray(entry["maps"])),
			]
			_bestiary_rows.add_child(VfWidgets.wrapped(text, 12, color))
		var discovered := 0
		for entry in rpg.journal.map_entries(rpg.stage):
			if bool(entry["discovered"]):
				discovered += 1
		_discovery.text = "Peta dikunjungi %d/%d · jurnal dan bestiary tersimpan lokal di profil ini." % [
			discovered, rpg.catalog.map_count(),
		]


class RegionMap:
	extends Control
	var selected := 0
	var current := 0
	var discovered: Array = []
	const POS := [Vector2(0.12,0.50),Vector2(0.31,0.50),Vector2(0.49,0.50),Vector2(0.67,0.68),Vector2(0.82,0.68),Vector2(0.90,0.30),Vector2(0.60,0.26),Vector2(0.80,0.16)]
	const NAMES := ["Kampung","Hutan","Danau","Gua","Reruntuhan","Menara","Pasar","Pelabuhan"]
	const LINKS := [[0,1],[1,2],[2,3],[3,4],[4,5],[2,6],[6,7]]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 156)
		resized.connect(queue_redraw)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size), Color("#0b2131"))
		for link in LINKS:
			var a: int = link[0]
			var b: int = link[1]
			var visited := a < discovered.size() and b < discovered.size() and bool(discovered[a]) and bool(discovered[b])
			draw_line(POS[a] * size, POS[b] * size, VfTheme.TEAL if visited else Color("#46616a"), 2 if visited else 1, true)
		var font := ThemeDB.fallback_font
		for i in POS.size():
			var at: Vector2 = POS[i] * size
			var found := i < discovered.size() and bool(discovered[i])
			var accent := VfTheme.TEAL if found or i == current else VfTheme.MUTED
			if i == selected: draw_circle(at, 12, Color(VfTheme.GOLD,0.30))
			draw_circle(at, 7 if i == current else 5, accent)
			if i == current: draw_arc(at, 10, 0, TAU, 24, VfTheme.IVORY, 2, true)
			var label = NAMES[i] if size.x >= 600 or i == selected or i == current else str(i+1)
			draw_string(font, at + Vector2(-42, 21), label, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, accent)


class MapPage:
	extends VfPage

	const LAYOUT := preload("res://scenes/ui/pages/MapPage.tscn")

	var _preview: MapPreview
	var _detail: Label
	var _name: Label
	var _chips: HFlowContainer
	var _selected := 0
	var _route_map: RegionMap
	var _layout: VBoxContainer

	func page_title() -> String:
		return "Peta"

	func build() -> void:
		_layout = LAYOUT.instantiate() as VBoxContainer
		add_child(_layout)
		bind_layout(_layout)
		add_head("map", "Peta Lembah Sinar", "Jelajahi jalur yang menghubungkan delapan wilayah.")
		_selected = rpg.stage.map_id
		var body := add_scroll_body()
		_route_map = RegionMap.new()
		body.get_node("RouteSlot").add_child(_route_map)
		_chips = body.get_node("Chips") as HFlowContainer
		for i in rpg.catalog.map_count():
			var chip := VfWidgets.chip(rpg.catalog.map_name(i))
			chip.toggle_mode = true
			var index := i
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_selected = index
				refresh()
			)
			mark_focus(chip, "map.region.%d" % i)
			chip.set_meta("vf_map", i)
			_chips.add_child(chip)

		_name = body.get_node("DetailCard/DetailBox/Name") as Label
		_preview = MapPreview.new()
		_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_preview.custom_minimum_size = Vector2(0, 190)
		body.get_node("DetailCard/DetailBox/PreviewSlot").add_child(_preview)
		_detail = body.get_node("DetailCard/DetailBox/Detail") as Label

	## The scene root owns the gap between head and body, so mirror the page's
	## compact separation onto it (VfPage.set_compact only changes the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _layout != null:
			_layout.add_theme_constant_override("separation", 6 if compact else 10)

	func refresh() -> void:
		if _preview == null:
			return
		for child in _chips.get_children():
			if child is Button and child.has_meta("vf_map"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_map")) == _selected)
		var info := data.map_info(_selected)
		var entry: Dictionary = _entry_for(_selected)
		_name.text = "%s · peta %d · %s" % [
			info.get("name", "?"), _selected, "dikunjungi" if bool(entry.get("discovered", false)) else "belum dikunjungi",
		]
		if _route_map != null:
			_route_map.current = rpg.stage.map_id
			_route_map.selected = _selected
			_route_map.discovered = rpg.journal.discovered_maps.duplicate()
			_route_map.queue_redraw()
		var visited := bool(entry.get("discovered", false)) or _selected == rpg.stage.map_id
		if visited:
			_preview.set_map(info, rpg.stage.crate_tile(_selected), rpg.position if _selected == rpg.stage.map_id else Vector2(-1,-1))
			_preview.show()
			_detail.text = "Musuh dikalahkan %d/%d · Pengawas %d/%d · %s" % [int(entry.get("enemies_cleared", 0)), int(entry.get("enemies_total", 0)), int(entry.get("trainers_cleared", 0)), int(entry.get("trainers_total", 0)), "Lokasi saat ini" if _selected == rpg.stage.map_id else "Wilayah pernah dijelajahi"]
		else:
			_preview.hide()
			_detail.text = "Wilayah belum dijelajahi. Ikuti jalur dan petunjuk di dunia untuk membuka peta."

	func _entry_for(map: int) -> Dictionary:
		for entry in rpg.journal.map_entries(rpg.stage):
			if int(entry["index"]) == map:
				return entry
		return {}

	func _crate_text(map: int) -> String:
		var tile := rpg.stage.crate_tile(map)
		return "%d,%d" % [tile.x, tile.y] if tile.x >= 0 else "tidak ada"


class PartyPage:
	extends VfPage

	const LAYOUT := preload("res://scenes/ui/pages/PartyPage.tscn")

	var _member_bar: GridContainer
	var _portrait: TextureRect
	var _name: Label
	var _meta: Label
	var _hp: ProgressBar
	var _hp_text: Label
	var _stats: VBoxContainer
	var _skills: Label
	var _progress: Label
	var _layout: VBoxContainer

	func page_title() -> String:
		return "Regu"

	## Large Vol.6 illustration in the character stage instead of the hub art.
	func character_art(index: int) -> Texture2D:
		return data.menu_illustration(index)

	## The stage line keeps only job + level: HP lives on the resource gauge
	## and ATK/DEF in the statistics block, each shown once.
	func character_stats_text(index: int, _stats: Dictionary) -> String:
		var job := int(rpg.party.primary_job(index))
		var progress: Dictionary = rpg.party.jobs.to_dict()
		var jp_rows: Array = progress.get("jp", [])
		var jp := 0
		if index < jp_rows.size() and job < (jp_rows[index] as Array).size():
			jp = int(jp_rows[index][job])
		var level := 1 + jp / maxi(1, rpg.catalog.jp_per_level())
		return "%s · Lv %d · %d JP" % [rpg.catalog.job_name(job), level, jp]

	func build() -> void:
		_layout = LAYOUT.instantiate() as VBoxContainer
		add_child(_layout)
		bind_layout(_layout)
		add_head("status", "REGU", "Empat pengembara, satu ekspedisi.")
		_member_bar = member_bar()
		place_member_bar(_member_bar)
		var body := add_scroll_body()
		_portrait = body.get_node("DetailCard/Row/Portrait") as TextureRect
		_name = body.get_node("DetailCard/Row/Info/Name") as Label
		_meta = body.get_node("DetailCard/Row/Info/Meta") as Label
		_hp = body.get_node("DetailCard/Row/Info/HpBar") as ProgressBar
		_hp_text = body.get_node("DetailCard/Row/Info/HpText") as Label
		_stats = body.get_node("Stats") as VBoxContainer
		_skills = body.get_node("Skills") as Label
		_progress = body.get_node("Progress") as Label

	## The scene root owns the gap between head, member bar and body, so mirror
	## the page's compact separation onto it (VfPage.set_compact only changes
	## the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _layout != null:
			_layout.add_theme_constant_override("separation", 6 if compact else 10)

	func refresh() -> void:
		if _name == null:
			return
		_sync_member_bar(_member_bar)
		var i := data.selected_ally
		_name.text = str(rpg.catalog.ally(i).get("name", "Anggota"))
		var path := data.portrait_path(i)
		_portrait.texture = load(path) if path != "" else null
		var job := int(rpg.party.primary_job(i))
		var secondary := int(rpg.party.secondary[i])
		_meta.text = "%s · job utama %s%s" % [
			data.ally_role(i), rpg.catalog.job_name(job),
			"" if secondary == 255 else " · sekunder " + rpg.catalog.job_name(secondary),
		]
		_hp.max_value = maxi(1, rpg.party.max_hp(i))
		_hp.value = rpg.party.hp[i]
		_hp_text.text = "HP %d/%d" % [rpg.party.hp[i], rpg.party.max_hp(i)]
		for child in _stats.get_children():
			_stats.remove_child(child)
			child.queue_free()
		var stats: Dictionary = rpg.party.effective_stats(i)
		var base: Dictionary = rpg.catalog.ally(i).get("base_stats", {})
		_stats.add_child(VfWidgets.stat_row("ATK", "%d (dasar %d)" % [stats["atk"], int(base.get("atk", 0))]))
		_stats.add_child(VfWidgets.stat_row("DEF", "%d (dasar %d)" % [stats["def"], int(base.get("def", 0))]))
		_stats.add_child(VfWidgets.stat_row("SPD", str(base.get("speed", 0.0))))
		_stats.add_child(VfWidgets.stat_row("Perlengkapan", str(rpg.catalog.equipment_entry(int(rpg.party.equipped[i])).get("name", "-"))))
		_stats.add_child(VfWidgets.stat_row("Talisman", str(rpg.catalog.talisman_entry(int(rpg.party.talisman)).get("name", "-"))))
		var names: Array[String] = []
		for stable_id in rpg.party.skill_list(i):
			var skill := rpg.catalog.skill_by_id(stable_id)
			if not skill.is_empty():
				names.append("%s (%s, %d AP)" % [skill.get("name", "?"), skill.get("kind", "?"), int(skill.get("ap_cost", 0))])
		_skills.text = "\n".join(names) if not names.is_empty() else "Belum ada skill."
		var progress: Dictionary = rpg.party.jobs.to_dict()
		var job_jp: Array = progress.get("jp", [])
		var jp_line: Array[String] = []
		for j in rpg.catalog.job_count():
			if i < job_jp.size():
				var row_jp: Array = job_jp[i]
				if j < row_jp.size():
					jp_line.append("%s %d" % [rpg.catalog.job_name(j), int(row_jp[j])])
		_progress.text = "JP per job: %s · mastery %d JP · level 1 + JP/%d" % [
			" · ".join(jp_line), rpg.catalog.mastery_threshold(), rpg.catalog.jp_per_level(),
		]
