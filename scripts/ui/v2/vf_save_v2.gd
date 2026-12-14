class_name VfSaveV2
extends VBoxContainer
## Vector Flow V2 save page.
##
## Same persistence contract as the legacy SavePage: the existing RpgSession
## slot store (three slots, revision-checked writes, profile-local data) with
## a confirmation before overwriting or deleting. No second save format.
##
## Port ke Rust (gdext): VvVfSaveV2 memegang keputusan murni teks (caption chip,
## kartu slot, catatan lokal, banner aksi, pesan konfirmasi); RpgSession, dialog,
## dan fokus tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

var menu: VfMenuV2
var rpg: RpgSession

const SLOT_MIN := 1
const SLOT_MAX := 3
const CONFIRMATION_SCENE := preload("res://scenes/ui/v2/pages/VectorFlowSaveConfirmationV2.tscn")

@export var slot_chip_minimum := Vector2(72, 36)

var _profile: LineEdit
var _profile_apply: Button
var _slot_chips: HFlowContainer
var _slot_state: Label
var _slot: Label
var _slot_progress: Label
var _local: Label
var _status: Label
var _save: Button
var _load: Button
var _clear: Button
var _selected_slot := 1


func _ready() -> void:
	_profile = get_node_or_null("ProfileRow/ProfileEdit") as LineEdit
	_profile_apply = get_node_or_null("ProfileRow/ProfileApply") as Button
	_slot_chips = get_node_or_null("SlotChips") as HFlowContainer
	_slot_state = get_node_or_null("SlotCard/Details/SlotState") as Label
	_slot = get_node_or_null("SlotCard/Details/SlotLine") as Label
	_slot_progress = get_node_or_null("SlotCard/Details/SlotProgress") as Label
	_local = get_node_or_null("SlotCard/Details/LocalLine") as Label
	_save = get_node_or_null("Actions/Save") as Button
	_load = get_node_or_null("Actions/Load") as Button
	_clear = get_node_or_null("Actions/Clear") as Button
	_status = get_node_or_null("Status") as Label
	rpg = RpgSession.shared()
	if _profile != null:
		_profile.text = rpg.profile_ref
		_profile.placeholder_text = "nama profil lokal"
	if _profile_apply != null:
		_profile_apply.pressed.connect(_on_profile)
	if _save != null:
		_save.pressed.connect(_on_save)
	if _load != null:
		_load.pressed.connect(_on_load)
	if _clear != null:
		_clear.pressed.connect(_on_clear)
	_build_slot_chips()
	refresh()


func _build_slot_chips() -> void:
	if _slot_chips == null:
		return
	for slot in range(SLOT_MIN, SLOT_MAX + 1):
		var chip := Button.new()
		chip.name = "Slot%d" % slot
		chip.text = "Slot %d" % slot
		chip.toggle_mode = true
		chip.custom_minimum_size = slot_chip_minimum
		chip.theme_type_variation = "VfChoice"
		chip.add_theme_font_size_override("font_size", 14)
		chip.set_meta("vf_slot", slot)
		var index := slot
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			_selected_slot = index
			refresh()
		)
		_slot_chips.add_child(chip)


func refresh() -> void:
	if rpg == null or _save == null:
		return
	if _profile != null and not _profile.has_focus():
		_profile.text = rpg.profile_ref
	if _slot_chips != null:
		for child in _slot_chips.get_children():
			var chip := child as Button
			if chip != null and chip.has_meta("vf_slot"):
				var slot := int(chip.get_meta("vf_slot"))
				var selected := slot == _selected_slot
				chip.set_pressed_no_signal(selected)
				chip.text = _slot_chip_text(slot, selected)
	var row := _slot_row(_selected_slot)
	var occupied := bool(row.get("exists", false))
	var readable := occupied and bool(row.get("ok", false))
	if ClassDB.class_exists("VvVfSaveV2"):
		var summary: Dictionary = rpg.decode_stage_summary(str(row.get("stage_state", ""))) if readable else {}
		var map_name := str(rpg.catalog.map_name(int(row["map_id"]))) if readable else ""
		var card: Dictionary = ClassDB.class_call_static("VvVfSaveV2", "slot_card", _selected_slot, occupied, readable, map_name, int(summary.get("coins", 0)), int(summary.get("tonics", 0)), int(row.get("revision", 0)), str(row.get("saved_at", "?")), str(row.get("reason", "tidak terbaca")))
		_slot_progress.visible = bool(card["progress_visible"])
		_slot_state.text = str(card["state_text"])
		_slot.text = str(card["slot_text"])
		if bool(card["progress_visible"]):
			_slot_progress.text = str(card["progress_text"])
	else:
		_gd_refresh_card(row, occupied, readable)
	var local: Dictionary = rpg.store.read_local()
	if ClassDB.class_exists("VvVfSaveV2"):
		var local_ok := bool(local.get("ok", false))
		var member_count := 0
		var discovered := 0
		if local_ok:
			var envelope: Dictionary = local["envelope"]
			var party: Dictionary = envelope.get("party", {})
			var journal: Dictionary = envelope.get("journal", {})
			member_count = (party.get("hp", []) as Array).size()
			discovered = (journal.get("discovered_maps", []) as Array).count(true)
		_local.text = str(ClassDB.class_call_static("VvVfSaveV2", "local_text", local_ok, member_count, discovered, str(local.get("reason", "Belum ada data lokal."))))
	else:
		_gd_refresh_local(local)
	_load.disabled = not readable
	_clear.disabled = not occupied


func _slot_row(slot: int) -> Dictionary:
	for row in rpg.slot_summaries():
		if int(row.get("slot", 0)) == slot:
			return row
	return {}


func _on_profile() -> void:
	if menu != null:
		menu.cue("confirm")
	rpg.set_profile(_profile.text)
	_selected_slot = rpg.current_slot
	if menu != null:
		menu.refresh_context()
	_status.text = _profile_text(rpg.profile_ref)
	_status.add_theme_color_override("font_color", Color("94a8ab"))
	refresh()


func _on_save() -> void:
	if menu != null:
		menu.cue("confirm")
	var result: Dictionary = rpg.save_slot(_selected_slot)
	if bool(result.get("needs_confirmation", false)):
		var selected := _selected_slot
		_ask("Ganti simpanan?", _overwrite_message(selected), func() -> void:
			_report_save(rpg.save_slot(selected, true))
		)
		return
	_report_save(result)


func _report_save(result: Dictionary) -> void:
	if ClassDB.class_exists("VvVfSaveV2"):
		var state: Dictionary = ClassDB.class_call_static("VvVfSaveV2", "save_result_text", result)
		_status.text = str(state["text"])
		_status.add_theme_color_override("font_color", Color("37cdbc") if bool(state["ok"]) else Color("e75c45"))
	else:
		_gd_report_save(result)
	refresh()


func _on_load() -> void:
	if menu != null:
		menu.cue("confirm")
	var result: Dictionary = rpg.load_slot(_selected_slot)
	if ClassDB.class_exists("VvVfSaveV2"):
		var state: Dictionary = ClassDB.class_call_static("VvVfSaveV2", "load_result_text", result)
		_status.text = str(state["text"])
		_status.add_theme_color_override("font_color", Color("37cdbc") if bool(state["ok"]) else Color("e75c45"))
	else:
		_gd_on_load(result)
	refresh()


func _on_clear() -> void:
	var selected := _selected_slot
	_ask("Hapus simpanan?", _delete_message(selected), func() -> void:
		_clear_confirmed(selected)
	)


func _clear_confirmed(slot: int) -> void:
	if menu != null:
		menu.cue("back")
	var result: Dictionary = rpg.clear_slot(slot)
	if ClassDB.class_exists("VvVfSaveV2"):
		var state: Dictionary = ClassDB.class_call_static("VvVfSaveV2", "clear_result_text", result, slot)
		_status.text = str(state["text"])
		_status.add_theme_color_override("font_color", Color("94a8ab") if bool(state["ok"]) else Color("e75c45"))
	else:
		_gd_clear_confirmed(result, slot)
	refresh()


## Confirmation dialog for destructive slot actions (same flow as legacy).
func _ask(title: String, message: String, action: Callable) -> void:
	var dialog := CONFIRMATION_SCENE.instantiate() as ConfirmationDialog
	dialog.title = title
	dialog.dialog_text = message
	dialog.get_ok_button().theme_type_variation = &"VfConfirm"
	var previous_focus := get_viewport().gui_get_focus_owner()
	dialog.confirmed.connect(func() -> void:
		action.call()
		dialog.queue_free()
		if is_instance_valid(previous_focus):
			previous_focus.grab_focus.call_deferred()
	)
	var dismiss := func() -> void:
		dialog.hide()
		dialog.queue_free()
		if is_instance_valid(previous_focus):
			previous_focus.grab_focus.call_deferred()
	dialog.canceled.connect(dismiss)
	dialog.window_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			dialog.set_input_as_handled()
			dismiss.call()
	)
	add_child(dialog)
	var width := mini(384, int(get_viewport_rect().size.x) - 24)
	dialog.popup_centered(Vector2i(width, 154))
	var cancel := dialog.get_cancel_button()
	if cancel != null:
		cancel.grab_focus.call_deferred()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _slot_chip_text(slot: int, selected: bool) -> String:
	if ClassDB.class_exists("VvVfSaveV2"):
		return str(ClassDB.class_call_static("VvVfSaveV2", "slot_chip_text", slot, selected))
	return "◆  Slot %d" % slot if selected else "Slot %d" % slot


func _profile_text(profile_ref: String) -> String:
	if ClassDB.class_exists("VvVfSaveV2"):
		return str(ClassDB.class_call_static("VvVfSaveV2", "profile_text", profile_ref))
	return "Profil: %s" % profile_ref


func _overwrite_message(slot: int) -> String:
	if ClassDB.class_exists("VvVfSaveV2"):
		return str(ClassDB.class_call_static("VvVfSaveV2", "overwrite_message", slot))
	return "Progres Slot %d akan diganti dengan perjalanan sekarang. Slot lain tetap aman." % slot


func _delete_message(slot: int) -> String:
	if ClassDB.class_exists("VvVfSaveV2"):
		return str(ClassDB.class_call_static("VvVfSaveV2", "delete_message", slot))
	return "Slot %d akan dihapus. Tindakan ini tidak mengubah slot lain." % slot


func _gd_refresh_card(row: Dictionary, occupied: bool, readable: bool) -> void:
	_slot_progress.visible = occupied
	if readable:
		var summary: Dictionary = rpg.decode_stage_summary(str(row.get("stage_state", "")))
		_slot_state.text = "Slot %d  ·  TERSIMPAN" % _selected_slot
		_slot.text = rpg.catalog.map_name(int(row["map_id"]))
		_slot_progress.text = "%d koin  ·  %d tonik  ·  Revisi %d\n%s" % [
			int(summary.get("coins", 0)), int(summary.get("tonics", 0)),
			int(row.get("revision", 0)), str(row.get("saved_at", "?")).replace("T", "  ·  "),
		]
	elif occupied:
		_slot_state.text = "Slot %d  ·  RUSAK" % _selected_slot
		_slot.text = "Simpanan tidak terbaca"
		_slot_progress.text = str(row.get("reason", "tidak terbaca"))
	else:
		_slot_state.text = "Slot %d  ·  KOSONG" % _selected_slot
		_slot.text = "Belum ada simpanan"


func _gd_refresh_local(local: Dictionary) -> void:
	if bool(local.get("ok", false)):
		var envelope: Dictionary = local["envelope"]
		var party: Dictionary = envelope.get("party", {})
		var journal: Dictionary = envelope.get("journal", {})
		_local.text = "Catatan terakhir · %d anggota · %d wilayah ditemukan" % [
			(party.get("hp", []) as Array).size(), (journal.get("discovered_maps", []) as Array).count(true),
		]
	else:
		_local.text = str(local.get("reason", "Belum ada data lokal."))


func _gd_report_save(result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		_status.text = "Tersimpan · slot %d revisi %d." % [int(result["slot"]), int(result["revision"])]
		_status.add_theme_color_override("font_color", Color("37cdbc"))
	else:
		_status.text = "Gagal: %s" % str(result.get("reason", "tidak diketahui"))
		_status.add_theme_color_override("font_color", Color("e75c45"))


func _gd_on_load(result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		_status.text = "Dimuat · slot %d revisi %d." % [int(result["slot"]), int(result["revision"])]
		_status.add_theme_color_override("font_color", Color("37cdbc"))
		if str(result.get("local_note", "")) != "":
			_status.text += " " + str(result["local_note"])
	else:
		_status.text = "Gagal: %s" % str(result.get("reason", "tidak diketahui"))
		_status.add_theme_color_override("font_color", Color("e75c45"))


func _gd_clear_confirmed(result: Dictionary, slot: int) -> void:
	if bool(result.get("ok", false)):
		_status.text = "Slot %d dihapus." % slot
		_status.add_theme_color_override("font_color", Color("94a8ab"))
	else:
		_status.text = "Gagal menghapus: %s" % str(result.get("reason", "tidak diketahui"))
		_status.add_theme_color_override("font_color", Color("e75c45"))
