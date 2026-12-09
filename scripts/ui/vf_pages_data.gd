class_name VfPagesData
extends RefCounted
## Inventori, Perlengkapan and Skill & Job: data-driven previews of the
## legacy contract. Every number shown comes from VfData (which reads
## data/legacy/v1); controls only touch the UI session snapshot.


class InventoryPage:
	extends VfPage

	var _purse: Label
	var _target: Label
	var _target_bar: ProgressBar
	var _rule: Label
	var _use: Button
	var _buy: Button
	var _count: Label
	var _party_rows: VBoxContainer

	func page_title() -> String:
		return "Inventori"

	func build() -> void:
		add_head("inventory", "Inventori", "Kelola dan gunakan item.")
		var body := add_scroll_body()

		var card := VfWidgets.card()
		var card_box := VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 6)
		var item_row := HBoxContainer.new()
		item_row.add_theme_constant_override("separation", 8)
		item_row.add_child(VfWidgets.icon("inventory", 22, VfTheme.TEAL))
		_count = VfWidgets.label("Tonik ×0", 20, VfTheme.IVORY)
		item_row.add_child(_count)
		var price := VfWidgets.label("%d koin" % data.tonic_price(), 13, VfTheme.GOLD)
		price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		item_row.add_child(price)
		card_box.add_child(item_row)
		card_box.add_child(VfWidgets.wrapped("Memulihkan %d HP anggota yang paling terluka." % data.tonic_heal(), 14, VfTheme.MUTED))
		_purse = VfWidgets.label("", 13, VfTheme.TEAL)
		card_box.add_child(_purse)
		card.add_child(card_box)
		body.add_child(card)

		var target_card := VfWidgets.card(Color("#0d2537cc"))
		var target_box := VBoxContainer.new()
		target_box.add_theme_constant_override("separation", 6)
		target_box.add_child(VfWidgets.section("Penerima otomatis", 13))
		_target = VfWidgets.label("", 15, VfTheme.IVORY)
		target_box.add_child(_target)
		_target_bar = VfWidgets.hp_bar(0, 1, VfTheme.TEAL, 8)
		target_box.add_child(_target_bar)
		_rule = VfWidgets.wrapped("", 11, VfTheme.MUTED)
		target_box.add_child(_rule)
		target_card.add_child(target_box)
		body.add_child(target_card)

		body.add_child(VfWidgets.section("Kondisi regu", 13))
		_party_rows = VBoxContainer.new()
		_party_rows.add_theme_constant_override("separation", 3)
		body.add_child(_party_rows)

		var actions := add_actions()
		_use = VfWidgets.button("Pakai tonik", true)
		mark_focus(_use, "inventory.use")
		_use.pressed.connect(_on_use)
		actions.add_child(_use)
		_buy = VfWidgets.button("Beli tonik")
		mark_focus(_buy, "inventory.buy")
		_buy.pressed.connect(_on_buy)
		actions.add_child(_buy)

	func refresh() -> void:
		if _use == null:
			return
		var preview := data.tonic_preview()
		_count.text = "Tonik ×%d" % data.tonics
		_purse.text = "Koin %d · Tonik %d/%d" % [data.coins, data.tonics, data.tonic_max()]
		if int(preview["target"]) >= 0:
			_target.text = "Penerima: %s · HP %d/%d → %d (+%d)" % [
				preview["target_name"], preview["before"], preview["max"], preview["after"], preview["heal"],
			]
			_target_bar.max_value = maxi(1, int(preview["max"]))
			_target_bar.value = int(preview["before"])
		else:
			_target.text = "Penerima: tidak ada · semua anggota ber-HP penuh."
			_target_bar.max_value = 1
			_target_bar.value = 1
		_rule.text = "Aturan engine: " + str(preview["rule"]) + "."
		_use.disabled = int(preview["target"]) < 0 or data.tonics <= 0
		_use.tooltip_text = str(preview["use_reason"])
		_buy.disabled = str(preview["buy_reason"]) != ""
		_buy.tooltip_text = str(preview["buy_reason"])
		for child in _party_rows.get_children():
			_party_rows.remove_child(child)
			child.queue_free()
		for i in data.ally_count():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var name_label := VfWidgets.label(data.ally_name(i), 13, VfTheme.IVORY)
			name_label.custom_minimum_size = Vector2(88, 0)
			row.add_child(name_label)
			var bar := VfWidgets.hp_bar(data.hp[i], data.ally_max_hp(i), VfTheme.accent_for(i), 5)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(bar)
			row.add_child(VfWidgets.label("%d/%d" % [data.hp[i], data.ally_max_hp(i)], 12, VfTheme.MUTED))
			_party_rows.add_child(row)

	func _on_use() -> void:
		if menu != null:
			menu.cue("confirm")
		var result := data.use_tonic()
		if bool(result.get("ok", false)):
			if menu != null:
				menu.status("Tonik dipakai: +%d HP untuk %s." % [int(result["heal"]), data.ally_name(int(result["target"]))])
		else:
			if menu != null:
				menu.status(str(result.get("reason", "Tidak bisa memakai tonik.")))

	func _on_buy() -> void:
		if menu != null:
			menu.cue("confirm")
		var result := data.buy_tonic()
		if bool(result.get("ok", false)):
			if menu != null:
				menu.status("Membeli tonik · koin tersisa %d." % int(result["coins"]))
		else:
			if menu != null:
				menu.status(str(result.get("reason", "Tidak bisa membeli.")))


class GearPage:
	extends VfPage

	var _member_bar: GridContainer
	var _current: Label
	var _options: VBoxContainer
	var _preview: Label
	var _compare: VBoxContainer
	var _confirm: Button
	var _cancel: Button
	var _talisman: Label
	var _candidate := -1

	func page_title() -> String:
		return "Perlengkapan"

	func build() -> void:
		add_head("gear", "Perlengkapan", "Bandingkan stat sebelum memasang.")
		_member_bar = member_bar()
		add_child(_member_bar)
		var body := add_scroll_body()
		_current = VfWidgets.label("", 14, VfTheme.IVORY)
		body.add_child(_current)
		body.add_child(VfWidgets.section("Pilih perlengkapan", 13))
		_options = VBoxContainer.new()
		_options.add_theme_constant_override("separation", 4)
		body.add_child(_options)
		for i in data.equipment.size():
			var option := VfWidgets.button("", false, 38)
			option.alignment = HORIZONTAL_ALIGNMENT_LEFT
			option.toggle_mode = true
			var index := i
			option.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_candidate = index
				refresh()
			)
			mark_focus(option, "gear.item.%d" % i)
			option.set_meta("vf_item", i)
			_options.add_child(option)
		var preview_card := VfWidgets.card(Color("#0d2537cc"))
		_preview = VfWidgets.label("", 15, VfTheme.TEAL)
		_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		preview_card.add_child(_preview)
		body.add_child(preview_card)

		body.add_child(VfWidgets.section("Perbandingan atribut", 13))
		_compare = VBoxContainer.new()
		_compare.add_theme_constant_override("separation", 3)
		body.add_child(_compare)

		_talisman = VfWidgets.wrapped("", 12, VfTheme.MUTED)
		body.add_child(_talisman)

		var actions := add_actions()
		_confirm = VfWidgets.button("Pasang", true)
		mark_focus(_confirm, "gear.confirm")
		_confirm.pressed.connect(_on_confirm)
		actions.add_child(_confirm)
		_cancel = VfWidgets.button("Batal")
		mark_focus(_cancel, "gear.cancel")
		_cancel.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("back")
			_candidate = -1
			refresh()
		)
		actions.add_child(_cancel)

	func refresh() -> void:
		if _confirm == null:
			return
		_sync_member_bar(_member_bar)
		var current := int(data.equipped[data.selected_ally]) if data.selected_ally < data.equipped.size() else 0
		var candidate := _candidate if _candidate >= 0 else current
		var model := data.equipment_preview(data.selected_ally, candidate)
		_current.text = "Terpasang pada %s: %s" % [data.ally_name(data.selected_ally), data.equipment_name(current)]
		for child in _options.get_children():
			if child is Button and child.has_meta("vf_item"):
				var button := child as Button
				var index := int(button.get_meta("vf_item"))
				var delta := ""
				if index > 0:
					delta = " · +%d ATK" % data.equipment_atk(index) if data.equipment_atk(index) > 0 else ""
					if data.equipment_def(index) > 0:
						delta += " · +%d DEF" % data.equipment_def(index)
				button.text = data.equipment_name(index) + delta
				button.set_pressed_no_signal(index == candidate)
		var delta_atk := int(model["delta"]["atk"])
		var delta_def := int(model["delta"]["def"])
		_preview.text = "Pratinjau %s: ATK %d → %d (%s%d) · DEF %d → %d (%s%d)" % [
			model["item"], model["now"]["atk"], model["preview"]["atk"], "+" if delta_atk >= 0 else "", delta_atk,
			model["now"]["def"], model["preview"]["def"], "+" if delta_def >= 0 else "", delta_def,
		]
		if not bool(model["changed"]):
			_preview.text += " Pilih item lain untuk membandingkan."
		for child in _compare.get_children():
			_compare.remove_child(child)
			child.queue_free()
		var base_stats: Dictionary = data.ally(data.selected_ally).get("base_stats", {})
		_compare.add_child(VfWidgets.stat_row("HP", "%d/%d" % [data.hp[data.selected_ally], data.ally_max_hp(data.selected_ally)]))
		_compare.add_child(VfWidgets.stat_row("ATK", "%d → %d" % [model["now"]["atk"], model["preview"]["atk"]], VfTheme.TEAL))
		_compare.add_child(VfWidgets.stat_row("DEF", "%d → %d" % [model["now"]["def"], model["preview"]["def"]], VfTheme.TEAL))
		_compare.add_child(VfWidgets.stat_row("SPD", str(base_stats.get("speed", 0.0))))
		_confirm.text = "Pasang %s" % model["item"] if bool(model["changed"]) else "Pasang"
		_confirm.disabled = not bool(model["changed"])
		_cancel.disabled = not bool(model["changed"])
		_talisman.text = "Talisman: %s · %s" % [data.talisman_name(data.talisman), data.talisman_effect(data.talisman)]

	func _on_confirm() -> void:
		if menu != null:
			menu.cue("confirm")
		var current := int(data.equipped[data.selected_ally])
		var target := _candidate if _candidate >= 0 else current
		if target == current:
			return
		data.equip(data.selected_ally, target)
		_candidate = -1
		if menu != null:
			menu.status("%s dipasang pada %s." % [data.equipment_name(target), data.ally_name(data.selected_ally)])


class JobsPage:
	extends VfPage

	var _member_bar: GridContainer
	var _primary: Label
	var _secondary: Label
	var _job_options: HFlowContainer
	var _learn: Button
	var _skill_detail: Label
	var _skills: VBoxContainer
	var _job_confirm: Button
	var _job_candidate := -1
	var _skill_candidate := -1
	var _job_options_ally := -1
	var _job_hint: Label
	var _job_detail: Label
	var _auto_ally := -1

	func page_title() -> String:
		return "Skill & Job"

	func build() -> void:
		add_head("jobs", "Skill & Job", "Job sekunder dan pohon skill dari kontrak legacy.")
		_member_bar = member_bar()
		add_child(_member_bar)
		var body := add_scroll_body()
		_primary = VfWidgets.label("", 15, VfTheme.IVORY)
		_primary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_primary)
		_secondary = VfWidgets.label("", 14, VfTheme.MUTED)
		_secondary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(_secondary)

		body.add_child(VfWidgets.section("Job sekunder", 13))
		_job_options = HFlowContainer.new()
		_job_options.add_theme_constant_override("h_separation", 5)
		body.add_child(_job_options)
		var job_actions := HBoxContainer.new()
		job_actions.add_theme_constant_override("separation", 8)
		_job_confirm = VfWidgets.button("Pasang job sekunder", true)
		mark_focus(_job_confirm, "jobs.job_confirm")
		_job_confirm.pressed.connect(_on_job_confirm)
		job_actions.add_child(_job_confirm)
		body.add_child(job_actions)
		_job_hint = VfWidgets.label("", 12, VfTheme.MUTED)
		body.add_child(_job_hint)
		body.add_child(VfWidgets.section("Detail job utama", 13))
		_job_detail = VfWidgets.wrapped("", 13, VfTheme.MUTED)
		body.add_child(_job_detail)

		body.add_child(VfWidgets.section("Pohon skill", 13))
		_skills = VBoxContainer.new()
		_skills.add_theme_constant_override("separation", 4)
		body.add_child(_skills)
		_skill_detail = VfWidgets.wrapped("", 13, VfTheme.TEAL)
		body.add_child(_skill_detail)

		var actions := add_actions()
		_learn = VfWidgets.button("Pelajari skill", true)
		mark_focus(_learn, "jobs.learn")
		_learn.pressed.connect(_on_learn)
		actions.add_child(_learn)

	func _rebuild_skills() -> void:
		for child in _skills.get_children():
			_skills.remove_child(child)
			child.queue_free()
		var job := int(data.ally_primary_job(data.selected_ally))
		var tree: Array = data.jobs[job].get("tree", []) if job < data.jobs.size() else []
		for i in tree.size():
			var state := data.skill_state(data.selected_ally, job, i)
			var row := VfWidgets.button("", false, 34)
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.toggle_mode = true
			row.clip_text = true
			row.text = "%s · %s" % [state["name"], state["reason_text"]]
			row.tooltip_text = "%s · %d AP · daya %d" % [state["kind"], state["ap_cost"], state["power"]]
			var index := i
			row.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_skill_candidate = index
				refresh()
			)
			mark_focus(row, "jobs.skill.%d" % i)
			row.set_meta("vf_skill", i)
			row.set_pressed_no_signal(i == _skill_candidate)
			_skills.add_child(row)

	func _rebuild_job_options() -> void:
		_job_options_ally = data.selected_ally
		for child in _job_options.get_children():
			_job_options.remove_child(child)
			child.queue_free()
		for option in data.secondary_options(data.selected_ally):
			var index := int(option["index"])
			var chip := VfWidgets.chip(str(option.get("label", option["name"])))
			chip.disabled = bool(option["disabled"])
			chip.tooltip_text = str(option["reason"])
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_job_candidate = index
				refresh()
			)
			mark_focus(chip, "jobs.job.%d" % index)
			chip.set_meta("vf_job", index)
			_job_options.add_child(chip)

	func refresh() -> void:
		if _learn == null:
			return
		_sync_member_bar(_member_bar)
		var ally := data.selected_ally
		var job := int(data.ally_primary_job(ally))
		var state := data.jp_state(ally, job)
		_primary.text = "Utama: %s · Lv %d · JP %d (batas %d) · terpakai %d · tersisa %d" % [
			data.job_name(job), state["level"], state["jp"], state["max"], state["spent"], state["available"],
		]
		var sec := int(data.secondary[ally])
		_secondary.text = "Sekunder: %s" % data.job_name(sec) if sec != VfData.NO_JOB else "Sekunder: tidak ada"
		if _job_options_ally != ally:
			_rebuild_job_options()
		if _auto_ally != ally:
			_auto_ally = ally
			_skill_candidate = -1
			var ally_tree: Array = data.jobs[job].get("tree", []) if job < data.jobs.size() else []
			for i in ally_tree.size():
				var candidate_state := data.skill_state(ally, job, i)
				if str(candidate_state["reason"]) == "ok" or str(candidate_state["reason"]) == "jp":
					_skill_candidate = i
					break
			if _skill_candidate < 0 and not ally_tree.is_empty():
				_skill_candidate = 0
		_rebuild_skill_rows()
		var current_job := sec
		var job_target := _job_candidate if _job_candidate >= 0 else current_job
		for child in _job_options.get_children():
			if child is Button and child.has_meta("vf_job"):
				var button := child as Button
				button.set_pressed_no_signal(int(button.get_meta("vf_job")) == job_target)
		_job_confirm.disabled = job_target == current_job
		_job_confirm.text = "Pasang %s" % data.job_name(job_target) if job_target != current_job else "Pasang job sekunder"
		_job_hint.text = "Pilih job lain di atas untuk memasang." if _job_confirm.disabled else ""
		var job_skill_names: Array[String] = []
		for stable_id in data.jobs[job].get("skill_ids", []):
			var job_skill := data.skill_by_id(str(stable_id))
			if not job_skill.is_empty():
				job_skill_names.append("%s (%d AP)" % [job_skill.get("name", "?"), int(job_skill.get("ap_cost", 0))])
		_job_detail.text = "Skill %s: %s" % [data.job_name(job), ", ".join(job_skill_names)]
		if _skill_candidate >= 0:
			var skill := data.skill_state(ally, job, _skill_candidate)
			_skill_detail.text = "Terpilih: %s · %s · %d AP · daya %d. %s" % [
				skill["name"], skill["kind"], skill["ap_cost"], skill["power"], skill["reason_text"],
			]
			_learn.disabled = not bool(skill["available"])
			_learn.text = "Pelajari %s" % skill["name"]
		else:
			_skill_detail.text = "Pilih satu skill untuk melihat pratinjau biaya dan prasyarat."
			_learn.disabled = true
			_learn.text = "Pelajari skill"

	func _rebuild_skill_rows() -> void:
		var existing := _skills.get_child_count()
		var job := int(data.ally_primary_job(data.selected_ally))
		var tree: Array = data.jobs[job].get("tree", []) if job < data.jobs.size() else []
		if existing != tree.size():
			_rebuild_skills()
			return
		for i in tree.size():
			var state := data.skill_state(data.selected_ally, job, i)
			var row := _skills.get_child(i) as Button
			if row == null:
				continue
			row.text = "%s · %s" % [state["name"], state["reason_text"]]
			row.set_pressed_no_signal(i == _skill_candidate)

	func _on_job_confirm() -> void:
		if menu != null:
			menu.cue("confirm")
		var target := _job_candidate if _job_candidate >= 0 else int(data.secondary[data.selected_ally])
		var result := data.set_secondary(data.selected_ally, target)
		if bool(result.get("ok", false)):
			_job_candidate = -1
			if menu != null:
				menu.status("%s memakai job sekunder %s." % [data.ally_name(data.selected_ally), data.job_name(target)])
		elif menu != null:
			menu.status(str(result.get("reason", "Tidak bisa memasang job.")))

	func _on_learn() -> void:
		if _skill_candidate < 0:
			return
		if menu != null:
			menu.cue("confirm")
		var result := data.learn_skill(data.selected_ally, int(data.ally_primary_job(data.selected_ally)), _skill_candidate)
		if bool(result.get("ok", false)):
			if menu != null:
				menu.status("%s dipelajari · sisa %d JP." % [result["name"], int(result["remaining"])])
			_skill_candidate = -1
		elif menu != null:
			menu.status(str(result.get("reason", "Tidak bisa mempelajari skill.")))
