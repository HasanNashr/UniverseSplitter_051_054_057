class_name VfPagesWorld
extends RefCounted
## Jurnal, Peta and Regu: world-facing read pages driven by the legacy
## contract (quests.json, maps.json, party.json).


class MapPreview:
	extends TextureRect

	var _texture: ImageTexture

	func _init() -> void:
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 200)

	func set_map(info: Dictionary) -> void:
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
		var spawn: Array = info.get("spawn", [0.0, 0.0])
		var sx := clampi(int(float(spawn[0]) / 16.0), 0, w - 1)
		var sy := clampi(int(float(spawn[1]) / 16.0), 0, h - 1)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var px := clampi(sx + dx, 0, w - 1)
				var py := clampi(sy + dy, 0, h - 1)
				image.set_pixel(px, py, VfTheme.GOLD if dx == 0 and dy == 0 else VfTheme.IVORY)
		_texture = ImageTexture.create_from_image(image)
		texture = _texture
		tooltip_text = "%s · %d×%d petak · spawn %d,%d" % [info.get("name", ""), w, h, sx, sy]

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

	func page_title() -> String:
		return "Jurnal"

	func build() -> void:
		add_head("journal", "Jurnal", "Misi, catatan, dan teka-teki.")
		var body := add_scroll_body()

		var main_card := VfWidgets.card()
		var main_box := VBoxContainer.new()
		main_box.add_theme_constant_override("separation", 6)
		main_box.add_child(VfWidgets.eyebrow("Misi utama"))
		main_box.add_child(VfWidgets.label(data.main_quest_title(), 21, VfTheme.IVORY))
		main_box.add_child(VfWidgets.wrapped(data.main_quest_text(), 14, VfTheme.GOLD))
		main_card.add_child(main_box)
		body.add_child(main_card)

		var side := data.side_quest()
		var side_card := VfWidgets.card(Color("#0d2537cc"))
		var side_box := VBoxContainer.new()
		side_box.add_theme_constant_override("separation", 6)
		side_box.add_child(VfWidgets.eyebrow("Misi sampingan"))
		side_box.add_child(VfWidgets.label(str(side.get("title", "Gema yang Hilang")), 18, VfTheme.IVORY))
		var objectives: Dictionary = side.get("objective_by_stage", {})
		side_box.add_child(VfWidgets.wrapped(str(objectives.get("none", "Cari Penjaga Mercusuar di Pelabuhan Titik.")), 13, VfTheme.MUTED))
		side_card.add_child(side_box)
		body.add_child(side_card)

		body.add_child(VfWidgets.section("Teka-teki", 13))
		for puzzle in data.puzzles():
			var card := VfWidgets.card(Color("#0b1d2ccc"))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", 4)
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 8)
			head.add_child(VfWidgets.label(str(puzzle["title"]), 16, VfTheme.TEAL))
			var source: Dictionary = puzzle["data"]
			var where := VfWidgets.label("peta %d" % int(source.get("map", 0)) if source.has("map") else "", 11, VfTheme.MUTED)
			where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			where.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			head.add_child(where)
			box.add_child(head)
			box.add_child(VfWidgets.wrapped(str(puzzle["detail"]), 13, VfTheme.MUTED))
			card.add_child(box)
			body.add_child(card)

		var note := VfWidgets.wrapped(
			"Jurnal memakai teks kontrak legacy apa adanya; progres cerita mengikuti flag simpanan saat mesin dunia tersedia.",
			11, VfTheme.MUTED
		)
		body.add_child(note)


class MapPage:
	extends VfPage

	var _preview: MapPreview
	var _detail: Label
	var _name: Label
	var _chips: HFlowContainer
	var _selected := 0

	func page_title() -> String:
		return "Peta"

	func build() -> void:
		add_head("map", "Peta", "Delapan wilayah kontrak legacy.")
		var body := add_scroll_body()
		_chips = HFlowContainer.new()
		_chips.add_theme_constant_override("h_separation", 5)
		_chips.add_theme_constant_override("v_separation", 4)
		body.add_child(_chips)
		for i in data.map_count():
			var info := data.map_info(i)
			var chip := VfWidgets.chip(str(info["name"]))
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

		var card := VfWidgets.card(Color("#0b1d2ccc"))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		_name = VfWidgets.label("", 18, VfTheme.IVORY)
		box.add_child(_name)
		_preview = MapPreview.new()
		_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_preview.custom_minimum_size = Vector2(0, 190)
		box.add_child(_preview)
		_detail = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		box.add_child(_detail)
		card.add_child(box)
		body.add_child(card)

	func refresh() -> void:
		if _preview == null:
			return
		for child in _chips.get_children():
			if child is Button and child.has_meta("vf_map"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_map")) == _selected)
		var info := data.map_info(_selected)
		_name.text = "%s · peta %d" % [info.get("name", "?"), int(info.get("index", 0))]
		_preview.set_map(info)
		var spawn: Array = info.get("spawn", [0.0, 0.0])
		_detail.text = "%d×%d petak · tile 16 px · spawn %.0f, %.0f · ID simpanan %d" % [
			int(info.get("w", 0)), int(info.get("h", 0)), float(spawn[0]), float(spawn[1]), int(info.get("index", 0)),
		]


class PartyPage:
	extends VfPage

	var _member_bar: GridContainer
	var _portrait: TextureRect
	var _name: Label
	var _meta: Label
	var _hp: ProgressBar
	var _hp_text: Label
	var _stats: VBoxContainer
	var _skills: Label

	func page_title() -> String:
		return "Regu"

	func build() -> void:
		add_head("status", "Regu", "Empat pengembara, satu ekspedisi.")
		_member_bar = member_bar()
		add_child(_member_bar)
		var body := add_scroll_body()
		var card := VfWidgets.card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_portrait = TextureRect.new()
		_portrait.custom_minimum_size = Vector2(96, 96)
		_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(_portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		_name = VfWidgets.label("", 22, VfTheme.IVORY)
		info.add_child(_name)
		_meta = VfWidgets.label("", 12, VfTheme.MUTED)
		info.add_child(_meta)
		_hp = VfWidgets.hp_bar(0, 1, VfTheme.TEAL, 7)
		info.add_child(_hp)
		_hp_text = VfWidgets.label("", 12, VfTheme.TEAL)
		info.add_child(_hp_text)
		row.add_child(info)
		card.add_child(row)
		body.add_child(card)

		body.add_child(VfWidgets.section("Statistik", 13))
		_stats = VBoxContainer.new()
		_stats.add_theme_constant_override("separation", 3)
		body.add_child(_stats)

		body.add_child(VfWidgets.section("Skill bawaan", 13))
		_skills = VfWidgets.wrapped("", 13, VfTheme.MUTED)
		body.add_child(_skills)

		body.add_child(VfWidgets.wrapped(
			"Sesi pratinjau memakai kontrak legacy v1: HP dari trace battle.seed7, JP dari kasus job v2-valid, persediaan awal 10 koin / 1 tonik.",
			12, VfTheme.MUTED
		))

	func refresh() -> void:
		if _name == null:
			return
		_sync_member_bar(_member_bar)
		var i := data.selected_ally
		_name.text = data.ally_name(i)
		var path := data.portrait_path(i)
		_portrait.texture = load(path) if path != "" else null
		var job := int(data.ally_primary_job(i))
		_meta.text = "%s · job utama %s" % [data.ally_role(i), data.job_name(job)]
		_hp.max_value = maxi(1, data.ally_max_hp(i))
		_hp.value = data.hp[i]
		_hp_text.text = "HP %d/%d" % [data.hp[i], data.ally_max_hp(i)]
		for child in _stats.get_children():
			_stats.remove_child(child)
			child.queue_free()
		var stats := data.effective_stats(i)
		var base: Dictionary = data.ally(i).get("base_stats", {})
		_stats.add_child(VfWidgets.stat_row("ATK", "%d (dasar %d)" % [stats["atk"], int(base.get("atk", 0))]))
		_stats.add_child(VfWidgets.stat_row("DEF", "%d (dasar %d)" % [stats["def"], int(base.get("def", 0))]))
		_stats.add_child(VfWidgets.stat_row("SPD", str(base.get("speed", 0.0))))
		_stats.add_child(VfWidgets.stat_row("Perlengkapan", data.equipment_name(int(data.equipped[i]))))
		_stats.add_child(VfWidgets.stat_row("Talisman", data.talisman_name(data.talisman)))
		var names: Array[String] = []
		for stable_id in data.ally(i).get("skill_ids", []):
			var skill := data.skill_by_id(str(stable_id))
			if not skill.is_empty():
				names.append("%s (%s, %d AP)" % [skill.get("name", "?"), skill.get("kind", "?"), int(skill.get("ap_cost", 0))])
		_skills.text = "\n".join(names) if not names.is_empty() else "Belum ada skill."
