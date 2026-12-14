class_name VfJournalV2
extends VBoxContainer
## Vector Flow V2 journal page.
##
## Migrated presentation: the same RpgSession journal services as the legacy
## page (main quest, side quest, puzzles, bestiary, discovered maps) rendered
## in V2 typography. No game state is changed.
##
## Port ke Rust (gdext): VvVfJournalV2 memegang keputusan murni (breakpoint
## kolom quest, status misi utama/sampingan, baris bestiary, label stage,
## hitungan wilayah). Node dan pembacaan RpgSession tetap di sini; fallback ke
## implementasi asli (_gd) bila ekstensi tidak dimuat.

const RustBridge = preload("res://core/rust_bridge.gd")

@export var entry_surface: StyleBox
@export_range(420, 900) var quest_column_breakpoint := 620

var rpg: RpgSession
var _quests: BoxContainer
var _main_title: Label
var _main_text: Label
var _main_status: Label
var _side_title: Label
var _side_text: Label
var _side_status: Label
var _puzzle_rows: VBoxContainer
var _bestiary_rows: VBoxContainer
var _discovery: Label


func _ready() -> void:
	_quests = get_node_or_null("Quests") as BoxContainer
	if _quests != null:
		resized.connect(_resize_quests)
		_resize_quests()
	_main_title = find_child("MainTitle") as Label
	_main_text = find_child("MainText") as Label
	_main_status = find_child("MainStatus") as Label
	_side_title = find_child("SideTitle") as Label
	_side_text = find_child("SideText") as Label
	_side_status = find_child("SideStatus") as Label
	_puzzle_rows = get_node_or_null("PuzzleRows") as VBoxContainer
	_bestiary_rows = get_node_or_null("BestiaryRows") as VBoxContainer
	_discovery = get_node_or_null("Discovery") as Label
	rpg = RpgSession.shared()
	refresh()


func _resize_quests() -> void:
	if _rust_available():
		_quests.vertical = bool(ClassDB.class_call_static("VvVfJournalV2", "quests_vertical", size.x, quest_column_breakpoint))
	else:
		_quests.vertical = size.x < quest_column_breakpoint


func refresh() -> void:
	if rpg == null or _main_text == null:
		return
	var main: Dictionary = rpg.journal.main_quest(rpg.stage)
	_main_title.text = str(main["title"])
	_main_text.text = str(main["text"])
	if _main_status != null:
		var status: Dictionary
		if _rust_available():
			status = ClassDB.class_call_static("VvVfJournalV2", "main_status", bool(main["done"]))
		else:
			status = _gd_main_status(bool(main["done"]))
		_main_status.text = str(status["text"])
		_main_status.add_theme_color_override("font_color", VfTheme.TEAL if str(status["tone"]) == "teal" else VfTheme.GOLD)
	var side: Dictionary = rpg.journal.side_quest(rpg.stage)
	_side_title.text = str(side["title"])
	if _side_status != null:
		if _rust_available():
			_side_status.text = str(ClassDB.class_call_static("VvVfJournalV2", "side_status", str(side["stage_label"])))
		else:
			_side_status.text = "MISI SAMPINGAN  ·  %s" % _gd_stage_label(str(side["stage_label"])).to_upper()
	_side_text.text = str(side["text"])
	_clear_rows(_puzzle_rows)
	for puzzle in rpg.journal.puzzles(rpg.stage):
		_add_entry(_puzzle_rows, str(puzzle["title"]), str(puzzle["progress"]), str(puzzle["detail"]))
	_clear_rows(_bestiary_rows)
	for entry in rpg.journal.bestiary_entries():
		var progress := ""
		var details := ""
		if _rust_available():
			progress = str(ClassDB.class_call_static("VvVfJournalV2", "bestiary_progress", entry))
			details = str(ClassDB.class_call_static("VvVfJournalV2", "bestiary_details", entry))
		else:
			progress = "Dilihat %d/%d  ·  Dikalahkan %d" % [entry["seen"], entry["total"], entry["defeated"]]
			details = "HP %d–%d  ·  %s" % [
				entry["hp_min"], entry["hp_max"], ", ".join(PackedStringArray(entry["maps"])),
			]
		_add_entry(_bestiary_rows, str(entry["name"]), progress, details)
	if _rust_available():
		_discovery.text = str(ClassDB.class_call_static("VvVfJournalV2", "discovery_text", RustBridge.plain(rpg.journal.map_entries(rpg.stage)), rpg.catalog.map_count()))
	else:
		var discovered := 0
		for entry in rpg.journal.map_entries(rpg.stage):
			if bool(entry["discovered"]):
				discovered += 1
		_discovery.text = "Wilayah dikunjungi %d/%d" % [discovered, rpg.catalog.map_count()]


func _clear_rows(rows: VBoxContainer) -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()


func _add_entry(rows: VBoxContainer, title: String, status: String, details: String) -> void:
	var card := PanelContainer.new()
	if entry_surface != null:
		card.add_theme_stylebox_override("panel", entry_surface)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 2)
	card.add_child(content)
	var heading := HFlowContainer.new()
	heading.add_theme_constant_override("h_separation", 12)
	content.add_child(heading)
	heading.add_child(_entry_label(title, 16, VfTheme.IVORY))
	heading.add_child(_entry_label(status, 14, VfTheme.GOLD))
	var description := _entry_label(details, 14, VfTheme.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(description)
	rows.add_child(card)


func _entry_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## --- Jembatan Rust + implementasi GDScript asli (fallback) ---


func _rust_available() -> bool:
	return ClassDB.class_exists("VvVfJournalV2")


func _gd_main_status(done: bool) -> Dictionary:
	return {
		"text": "MISI UTAMA  ·  SELESAI" if done else "MISI UTAMA  ·  AKTIF",
		"tone": "teal" if done else "gold",
	}


func _gd_stage_label(stage: String) -> String:
	const LABELS := {"none": "belum aktif", "active": "aktif", "boss_down": "bos tumbang", "done": "selesai"}
	return str(LABELS.get(stage, stage))
