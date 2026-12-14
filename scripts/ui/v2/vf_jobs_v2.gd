class_name VfJobsV2
extends VBoxContainer
## Vector Flow V2 skill & job page.
##
## Migrated presentation over the same RpgSession services as the legacy
## JobsPage: skill tree state, JP/mastery, learning and the secondary job.
## Every mutation goes through `rpg.learn_skill` / `rpg.set_secondary`.
##
## Port ke Rust (gdext): VvVfJobsV2 memegang keputusan murni (teks ringkasan,
## mastery, alasan/status skill, detail & tooltip baris skill, status tombol
## job sekunder). Node dan mutasi RpgSession tetap di sini; fallback ke
## implementasi asli (_gd) bila ekstensi tidak dimuat.

var menu: VfMenuV2
var rpg: RpgSession

const NO_JOB := 255
const SKILL_ROW := preload("res://scenes/ui/v2/VectorFlowSkillRowV2.tscn")

var _member_bar: HFlowContainer
var _summary: Label
var _secondary_label: Label
var _mastery: Label
var _mastery_gauge: ProgressBar
var _job_view_chips: HFlowContainer
var _skills: VBoxContainer
var _skill_detail: Label
var _job_options: HFlowContainer
var _job_hint: Label
var _learn: Button
var _job_confirm: Button
var _note: Label

var _skill_candidate := -1
var _job_candidate := -1
var _job_view := -1
var _tracked_ally := -1


func _ready() -> void:
	_member_bar = get_node_or_null("MemberBar") as HFlowContainer
	_summary = get_node_or_null("Summary") as Label
	_secondary_label = get_node_or_null("SecondaryLabel") as Label
	_mastery = get_node_or_null("Mastery") as Label
	_mastery_gauge = get_node_or_null("MasteryGauge") as ProgressBar
	_job_view_chips = get_node_or_null("JobViewChips") as HFlowContainer
	_skills = get_node_or_null("Skills") as VBoxContainer
	_skill_detail = get_node_or_null("SkillDetail") as Label
	_job_options = get_node_or_null("JobOptions") as HFlowContainer
	_job_hint = get_node_or_null("JobHint") as Label
	_learn = get_node_or_null("Actions/Learn") as Button
	_job_confirm = get_node_or_null("SecondaryActions/JobConfirm") as Button
	_note = get_node_or_null("Note") as Label
	rpg = RpgSession.shared()
	if _learn != null:
		_learn.pressed.connect(_on_learn)
	if _job_confirm != null:
		_job_confirm.pressed.connect(_on_job_confirm)
	_build_member_bar()
	refresh()


func _build_member_bar() -> void:
	if _member_bar == null:
		return
	for i in VfData.shared().ally_count():
		var button := Button.new()
		button.name = "Member%d" % i
		button.toggle_mode = true
		button.theme_type_variation = "VfChoice"
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_color", Color("94a8ab"))
		button.add_theme_color_override("font_pressed_color", Color("f1e9d8"))
		button.set_meta("vf_ally", i)
		var index := i
		button.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
				menu.select_character(index)
			else:
				VfData.shared().select_ally(index)
			refresh()
		)
		_member_bar.add_child(button)


func _sync_member_bar() -> void:
	if _member_bar == null:
		return
	var data := VfData.shared()
	var selected := data.selected_ally
	for child in _member_bar.get_children():
		var button := child as Button
		if button == null or not button.has_meta("vf_ally"):
			continue
		var index := int(button.get_meta("vf_ally"))
		button.text = data.ally_name(index)
		button.set_pressed_no_signal(index == selected)


func refresh() -> void:
	if rpg == null or _learn == null:
		return
	_sync_member_bar()
	var ally := VfData.shared().selected_ally
	if _tracked_ally != ally:
		_tracked_ally = ally
		_job_view = int(rpg.party.primary_job(ally))
		_skill_candidate = -1
		_job_candidate = -1
		var focus := get_viewport().gui_get_focus_owner()
		var replaces_focused_option := focus != null and _job_options.is_ancestor_of(focus)
		if _job_view_chips.get_child_count() == 0:
			_rebuild_job_view_chips()
		_rebuild_job_options()
		if replaces_focused_option and ally < _member_bar.get_child_count():
			(_member_bar.get_child(ally) as Control).grab_focus()
	var job := _job_view if _job_view >= 0 else int(rpg.party.primary_job(ally))
	var progress := rpg.party.jobs
	var mask := int(progress.learned[ally][job])
	if _rust_available():
		_summary.text = str(ClassDB.class_call_static("VvVfJobsV2", "summary_text", rpg.catalog.job_name(job), progress.level(ally, job), progress.available_jp(ally, job), progress.spent_jp(job, mask)))
	else:
		_summary.text = "%s · Lv %d\n%d JP tersedia · %d terpakai" % [
			rpg.catalog.job_name(job), progress.level(ally, job),
			progress.available_jp(ally, job), progress.spent_jp(job, mask),
		]
	var secondary := int(rpg.party.secondary[ally])
	if _rust_available():
		_secondary_label.text = str(ClassDB.class_call_static("VvVfJobsV2", "secondary_text", rpg.catalog.job_name(secondary), secondary != NO_JOB))
	else:
		_secondary_label.text = ("Sekunder: %s" % rpg.catalog.job_name(secondary)) if secondary != NO_JOB else "Sekunder: tidak ada"
	var mastery_id := rpg.catalog.mastery_skill_for(job)
	var mastery_name := str(rpg.catalog.skill_by_id(mastery_id).get("name", mastery_id))
	var mastery_target := progress.mastery_threshold()
	var job_jp := int(progress.jp[ally][job])
	if _rust_available():
		_mastery.text = str(ClassDB.class_call_static("VvVfJobsV2", "mastery_text", mastery_name, progress.is_mastered(ally, job), job_jp, mastery_target))
	else:
		_mastery.text = "Mastery · %s · %s" % [
			mastery_name, "Terbuka" if progress.is_mastered(ally, job) else "%d/%d JP" % [job_jp, mastery_target],
		]
	if _mastery_gauge != null:
		_mastery_gauge.max_value = maxi(1, mastery_target)
		_mastery_gauge.value = job_jp
	_sync_job_view_chips()
	var accessible := rpg.party.accessible_jobs(ally).has(job)
	_sync_skill_rows(ally, job, accessible)
	if _skill_candidate >= 0:
		var state: Dictionary = progress.skill_state(ally, job, _skill_candidate)
		if _rust_available():
			_skill_detail.text = str(ClassDB.class_call_static("VvVfJobsV2", "skill_detail_text", state, accessible))
			var learn: Dictionary = ClassDB.class_call_static("VvVfJobsV2", "learn_state", state, accessible)
			_learn.disabled = bool(learn["disabled"])
			_learn.accessibility_name = str(learn["accessibility"])
			_learn.tooltip_text = str(learn["tooltip"])
		else:
			var reason_text := _gd_reason_text(state)
			_skill_detail.text = "%s · %s · %d AP · daya %d\n%s" % [
				state["name"], state["kind"], int(state["ap_cost"]), int(state["power"]),
				reason_text if accessible else "Job ini hanya bisa dilihat. Pasang sebagai job sekunder untuk belajar.",
			]
			_learn.disabled = not (bool(state["available"]) and accessible)
			_learn.accessibility_name = "Pelajari %s" % state["name"]
			_learn.tooltip_text = reason_text if accessible else "Pasang sebagai job sekunder untuk belajar."
	else:
		_skill_detail.text = "Pilih satu skill untuk melihat pratinjau biaya dan prasyarat."
		_learn.disabled = true
		_learn.accessibility_name = ""
	_sync_job_options(ally)
	var current_secondary := int(rpg.party.secondary[ally])
	var target := _job_candidate if _job_candidate >= 0 else current_secondary
	if _rust_available():
		var confirm: Dictionary = ClassDB.class_call_static("VvVfJobsV2", "job_confirm_state", target, current_secondary, target == NO_JOB, rpg.catalog.job_name(target))
		_job_confirm.disabled = bool(confirm["disabled"])
		_job_confirm.text = str(confirm["text"])
		_job_confirm.accessibility_name = str(confirm["accessibility"])
		_job_hint.text = str(confirm["hint"])
	else:
		_job_confirm.disabled = target == current_secondary
		if target != current_secondary:
			_job_confirm.text = "Lepas job" if target == NO_JOB else "Pasang job"
			_job_confirm.accessibility_name = "Lepas job sekunder" if target == NO_JOB else "Pasang %s sebagai job sekunder" % rpg.catalog.job_name(target)
		else:
			_job_confirm.text = "Pasang job"
			_job_confirm.accessibility_name = "Pasang job sekunder"
		_job_hint.text = "Pilih job lain di atas untuk memasang." if _job_confirm.disabled else ""
	if _note != null and _note.text == "":
		_note.text = "Pohon skill hanya bisa dipelajari untuk job utama atau job sekunder."


func _reason_text(state: Dictionary) -> String:
	if _rust_available():
		return str(ClassDB.class_call_static("VvVfJobsV2", "reason_text", state))
	return _gd_reason_text(state)


func _gd_reason_text(state: Dictionary) -> String:
	if bool(state.get("learned", false)):
		return "Sudah dipelajari."
	match str(state.get("reason", "")):
		"requires":
			var requires := str(state.get("requires_name", ""))
			return "Terkunci: butuh %s." % requires if requires != "" else "Terkunci: prasyarat belum dipelajari."
		"jp":
			return "JP kurang: butuh %d JP." % int(state.get("cost", 0))
		"ok":
			return "Siap dipelajari · %d JP." % int(state.get("cost", 0))
	return "Terkunci · %d JP." % int(state.get("cost", 0))


func _rebuild_job_view_chips() -> void:
	if _job_view_chips == null:
		return
	for child in _job_view_chips.get_children():
		_job_view_chips.remove_child(child)
		child.queue_free()
	for j in rpg.catalog.job_count():
		var chip := Button.new()
		chip.name = "JobView%d" % j
		chip.text = rpg.catalog.job_name(j)
		chip.toggle_mode = true
		chip.theme_type_variation = "VfChoice"
		chip.add_theme_font_size_override("font_size", 14)
		chip.set_meta("vf_job_view", j)
		var index := j
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			_job_view = index
			_skill_candidate = -1
			refresh()
		)
		_job_view_chips.add_child(chip)


func _sync_job_view_chips() -> void:
	if _job_view_chips == null:
		return
	for child in _job_view_chips.get_children():
		var chip := child as Button
		if chip != null and chip.has_meta("vf_job_view"):
			chip.set_pressed_no_signal(int(chip.get_meta("vf_job_view")) == _job_view)


func _rebuild_skill_rows() -> void:
	if _skills == null:
		return
	for child in _skills.get_children():
		_skills.remove_child(child)
		child.queue_free()


func _sync_skill_rows(ally: int, job: int, accessible: bool) -> void:
	if _skills == null:
		return
	var tree: Array = rpg.catalog.job_tree(job)
	if _skills.get_child_count() != tree.size():
		_rebuild_skill_rows()
		for i in tree.size():
			var row := SKILL_ROW.instantiate() as Button
			row.name = "Skill%d" % i
			var index := i
			row.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_skill_candidate = index
				refresh()
			)
			_skills.add_child(row)
	for i in tree.size():
		var state: Dictionary = rpg.party.jobs.skill_state(ally, job, i)
		var row := _skills.get_child(i) as Button
		if row == null:
			continue
		var info: Dictionary
		if _rust_available():
			info = ClassDB.class_call_static("VvVfJobsV2", "skill_row_state", state, accessible)
		else:
			info = _gd_skill_row_state(state, accessible)
		var name_label := row.get_node("Inset/Row/Info/SkillName") as Label
		var state_label := row.get_node("Inset/Row/Info/SkillState") as Label
		var cost_label := row.get_node("Inset/Row/Cost/CostValue") as Label
		var icon := row.get_node("Inset/Row/Icon") as TextureRect
		name_label.text = str(info["name"])
		state_label.text = str(info["status"])
		cost_label.text = str(info["cost"])
		state_label.add_theme_color_override("font_color", Color("37cdbc") if str(info["tone"]) == "teal" else Color("94a8ab"))
		row.accessibility_name = str(info["accessibility"])
		row.tooltip_text = str(info["tooltip"])
		row.set_pressed_no_signal(i == _skill_candidate)
		var skill: Dictionary = state.get("skill", {})
		icon.texture = Vol2IconMap.icon_texture(Vol2IconMap.icon_for_skill(str(skill.get("stable_id", ""))))


func _skill_status(state: Dictionary, accessible: bool) -> String:
	if _rust_available():
		return str(ClassDB.class_call_static("VvVfJobsV2", "skill_status", state, accessible))
	return _gd_skill_status(state, accessible)


func _gd_skill_status(state: Dictionary, accessible: bool) -> String:
	if bool(state.get("learned", false)):
		return "Dipelajari"
	if not accessible:
		return "Lihat saja"
	match str(state.get("reason", "")):
		"jp":
			return "JP kurang"
		"ok":
			return "Siap dipelajari"
		_:
			return "Terkunci"


func _rebuild_job_options() -> void:
	if _job_options == null:
		return
	for child in _job_options.get_children():
		_job_options.remove_child(child)
		child.queue_free()
	for option in rpg.party.secondary_options(VfData.shared().selected_ally):
		var index := int(option["index"])
		var chip := Button.new()
		chip.name = "JobOption%d" % index
		chip.text = str(option.get("label", option["name"]))
		chip.toggle_mode = true
		chip.theme_type_variation = "VfChoice"
		chip.add_theme_font_size_override("font_size", 14)
		chip.disabled = bool(option["disabled"])
		chip.tooltip_text = str(option["reason"])
		chip.set_meta("vf_job", index)
		chip.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("select")
			_job_candidate = index
			refresh()
		)
		_job_options.add_child(chip)


func _sync_job_options(ally: int) -> void:
	if _job_options == null:
		return
	var target := _job_candidate if _job_candidate >= 0 else int(rpg.party.secondary[ally])
	for child in _job_options.get_children():
		var chip := child as Button
		if chip != null and chip.has_meta("vf_job"):
			chip.set_pressed_no_signal(int(chip.get_meta("vf_job")) == target)


func _on_learn() -> void:
	if _skill_candidate < 0:
		return
	if menu != null:
		menu.cue("confirm")
	var result: Dictionary = rpg.learn_skill(VfData.shared().selected_ally, _job_view, _skill_candidate)
	if _rust_available():
		_note.text = str(ClassDB.class_call_static("VvVfJobsV2", "learn_note", result))
	elif bool(result.get("ok", false)):
		_note.text = "%s dipelajari · sisa %d JP." % [str(result["name"]), int(result["remaining"])]
	else:
		_note.text = str(result.get("reason", "Tidak bisa mempelajari skill."))
	refresh()


func _on_job_confirm() -> void:
	if menu != null:
		menu.cue("confirm")
	var target := _job_candidate if _job_candidate >= 0 else int(rpg.party.secondary[VfData.shared().selected_ally])
	var result: Dictionary = rpg.set_secondary(VfData.shared().selected_ally, target)
	if _rust_available():
		_note.text = str(ClassDB.class_call_static("VvVfJobsV2", "job_note", str(rpg.catalog.ally(VfData.shared().selected_ally).get("name", "Anggota")), result))
	elif bool(result.get("ok", false)):
		_note.text = "%s memakai job sekunder %s." % [
			str(rpg.catalog.ally(VfData.shared().selected_ally).get("name", "Anggota")), str(result["name"]),
		]
	else:
		_note.text = str(result.get("reason", "Tidak bisa memasang job."))
	if bool(result.get("ok", false)):
		_job_candidate = -1
		_rebuild_after_secondary.call_deferred()


func _rebuild_after_secondary() -> void:
	_rebuild_job_options()
	_rebuild_job_view_chips()
	refresh()


## --- Jembatan Rust + implementasi GDScript asli (fallback) ---


func _rust_available() -> bool:
	return ClassDB.class_exists("VvVfJobsV2")


func _gd_skill_row_state(state: Dictionary, accessible: bool) -> Dictionary:
	var skill_name := str(state.get("name", "—"))
	var status := _gd_skill_status(state, accessible)
	var cost := "%d JP" % int(state.get("cost", 0))
	return {
		"name": skill_name,
		"status": status,
		"cost": cost,
		"tone": "teal" if bool(state.get("learned")) or (accessible and bool(state.get("available"))) else "muted",
		"accessibility": "%s, %s, %s" % [skill_name, status, cost],
		"tooltip": "%s · %d AP · daya %d\n%s" % [
			state.get("kind", ""), int(state.get("ap_cost", 0)), int(state.get("power", 0)), _gd_reason_text(state),
		],
	}
