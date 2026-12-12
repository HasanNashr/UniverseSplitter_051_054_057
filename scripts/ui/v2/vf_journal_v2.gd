class_name VfJournalV2
extends VBoxContainer
## Vector Flow V2 journal page.
##
## Migrated presentation: the same RpgSession journal services as the legacy
## page (main quest, side quest, puzzles, bestiary, discovered maps) rendered
## in V2 typography. No game state is changed.

var rpg: RpgSession
var _main_title: Label
var _main_text: Label
var _side_title: Label
var _side_text: Label
var _puzzle_rows: VBoxContainer
var _bestiary_rows: VBoxContainer
var _discovery: Label


func _ready() -> void:
	_main_title = get_node_or_null("MainQuest/MainTitle") as Label
	_main_text = get_node_or_null("MainQuest/MainText") as Label
	_side_title = get_node_or_null("SideQuest/SideTitle") as Label
	_side_text = get_node_or_null("SideQuest/SideText") as Label
	_puzzle_rows = get_node_or_null("PuzzleRows") as VBoxContainer
	_bestiary_rows = get_node_or_null("BestiaryRows") as VBoxContainer
	_discovery = get_node_or_null("Discovery") as Label
	rpg = RpgSession.shared()
	refresh()


func refresh() -> void:
	if rpg == null or _main_text == null:
		return
	var main: Dictionary = rpg.journal.main_quest(rpg.stage)
	_main_title.text = str(main["title"])
	_main_text.text = str(main["text"])
	_main_text.add_theme_color_override("font_color", Color("37cdbc") if bool(main["done"]) else Color("d8b478"))
	var side: Dictionary = rpg.journal.side_quest(rpg.stage)
	_side_title.text = "%s · tahap %s" % [side["title"], _stage_label(str(side["stage_label"]))]
	_side_text.text = str(side["text"])
	for child in _puzzle_rows.get_children():
		_puzzle_rows.remove_child(child)
		child.queue_free()
	for puzzle in rpg.journal.puzzles(rpg.stage):
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		var title := Label.new()
		title.text = str(puzzle["title"])
		title.add_theme_font_size_override("font_size", 18)
		title.add_theme_color_override("font_color", Color("37cdbc"))
		head.add_child(title)
		var progress := Label.new()
		progress.text = str(puzzle["progress"])
		progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		progress.add_theme_font_size_override("font_size", 14)
		progress.add_theme_color_override("font_color", Color("d8b478"))
		head.add_child(progress)
		_puzzle_rows.add_child(head)
		var detail := Label.new()
		detail.text = str(puzzle["detail"])
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_theme_font_size_override("font_size", 13)
		detail.add_theme_color_override("font_color", Color("94a8ab"))
		_puzzle_rows.add_child(detail)
	for child in _bestiary_rows.get_children():
		_bestiary_rows.remove_child(child)
		child.queue_free()
	for entry in rpg.journal.bestiary_entries():
		var defeated := int(entry["defeated"])
		var line := Label.new()
		line.text = "%s · dilihat %d/%d · dikalahkan %d · HP %d-%d · %s" % [
			entry["name"], entry["seen"], entry["total"], defeated, entry["hp_min"], entry["hp_max"],
			", ".join(PackedStringArray(entry["maps"])),
		]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 13)
		line.add_theme_color_override("font_color", Color("37cdbc") if defeated > 0 else Color("94a8ab"))
		_bestiary_rows.add_child(line)
	var discovered := 0
	for entry in rpg.journal.map_entries(rpg.stage):
		if bool(entry["discovered"]):
			discovered += 1
	_discovery.text = "Peta dikunjungi %d/%d · jurnal dan bestiary tersimpan lokal di profil ini." % [discovered, rpg.catalog.map_count()]


func _stage_label(stage: String) -> String:
	const LABELS := {"none": "belum aktif", "active": "aktif", "boss_down": "bos tumbang", "done": "selesai"}
	return str(LABELS.get(stage, stage))
