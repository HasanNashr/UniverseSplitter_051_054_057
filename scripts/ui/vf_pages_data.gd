class_name VfPagesData
extends RefCounted
## Inventori, Perlengkapan and Skill & Job: real gameplay pages backed by
## RpgSession (core/rpg). The legacy contract in data/legacy/v1 is the only
## source of definitions; every mutation goes through the session rules and
## every disabled control explains itself. Nothing is applied on preview.


class InventoryPage:
	extends VfPage

	const LAYOUT := preload("res://scenes/ui/pages/InventoryPage.tscn")

	var _member_bar: GridContainer
	var _purse: Label
	var _target: Label
	var _target_bar: ProgressBar
	var _rule: Label
	var _use: Button
	var _buy: Button
	var _count: Label
	var _item_icon: TextureRect
	var _shop: Label
	var _party_rows: VBoxContainer
	var _note: Label

	func page_title() -> String:
		return "Inventori"

	## The scene root owns the gap between head and body, so mirror the page's
	## compact separation onto it (VfPage.set_compact only changes the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _scene is Control:
			(_scene as Control).add_theme_constant_override("separation", 6 if compact else 10)

	func build() -> void:
		var layout := LAYOUT.instantiate()
		add_child(layout)
		bind_layout(layout)
		add_head("inventory", "Inventori", "Gunakan persediaan untuk memulihkan regu.")
		_member_bar = member_bar()
		place_member_bar(_member_bar)
		add_scroll_body()

		_count = _part("BodyArea/BodyScroll/BodyColumn/ItemCard/CardBox/ItemRow/Count") as Label
		_item_icon = _part("BodyArea/BodyScroll/BodyColumn/ItemCard/CardBox/ItemRow/ItemIcon") as TextureRect
		if _item_icon != null:
			# The scene ships a placeholder slot; the icon comes from the
			# registry so the id mapping stays in one place.
			_item_icon.texture = Vol2IconMap.icon_texture(Vol2IconMap.icon_for_item("item:tonik"))
			_item_icon.modulate = Color.WHITE
		var price := _part("BodyArea/BodyScroll/BodyColumn/ItemCard/CardBox/ItemRow/Price") as Label
		price.text = "%d koin" % rpg.catalog.tonic_price()
		var heal_note := _part("BodyArea/BodyScroll/BodyColumn/ItemCard/CardBox/HealNote") as Label
		heal_note.text = "Memulihkan %d HP anggota yang paling terluka." % rpg.catalog.tonic_heal()
		_purse = _part("BodyArea/BodyScroll/BodyColumn/ItemCard/CardBox/Purse") as Label
		_target = _part("BodyArea/BodyScroll/BodyColumn/TargetCard/TargetBox/Target") as Label
		_target_bar = _part("BodyArea/BodyScroll/BodyColumn/TargetCard/TargetBox/TargetBar") as ProgressBar
		_rule = _part("BodyArea/BodyScroll/BodyColumn/TargetCard/TargetBox/Rule") as Label
		_shop = _part("BodyArea/BodyScroll/BodyColumn/ShopCard/ShopBox/Shop") as Label
		_party_rows = _part("BodyArea/BodyScroll/BodyColumn/PartyRows") as VBoxContainer

		var actions := add_actions()
		_use = VfWidgets.button("Pakai tonik", true)
		mark_focus(_use, "inventory.use")
		_use.pressed.connect(_on_use)
		actions.add_child(_use)
		_buy = VfWidgets.button("Beli tonik")
		mark_focus(_buy, "inventory.buy")
		_buy.pressed.connect(_on_buy)
		actions.add_child(_buy)
		_note = VfWidgets.label("", 12, VfTheme.MUTED)
		_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		actions.add_child(_note)

	func refresh() -> void:
		if _use == null:
			return
		_sync_member_bar(_member_bar)
		var preview: Dictionary = rpg.inventory.use_preview(rpg.party)
		if ClassDB.class_exists("VvVfPagesData"):
			_count.text = str(ClassDB.class_call_static("VvVfPagesData", "inventory_count_text", rpg.inventory.tonics))
			_purse.text = str(ClassDB.class_call_static("VvVfPagesData", "inventory_purse_text", rpg.inventory.coins, rpg.inventory.tonics, rpg.inventory.max_tonics(), rpg.catalog.map_name(rpg.stage.map_id)))
			var target_state: Dictionary = ClassDB.class_call_static("VvVfPagesData", "inventory_target_state", preview)
			_target.text = str(target_state["text"])
			_target_bar.max_value = int(target_state["bar_max"])
			_target_bar.value = int(target_state["bar_value"])
			var use_state: Dictionary = ClassDB.class_call_static("VvVfPagesData", "inventory_use_state", preview)
			_use.disabled = bool(use_state["disabled"])
			_use.tooltip_text = str(use_state["tooltip"])
			var shop: Dictionary = rpg.inventory.buy_preview()
			var shop_state: Dictionary = ClassDB.class_call_static("VvVfPagesData", "inventory_shop_state", shop, rpg.inventory.max_tonics())
			_buy.disabled = bool(shop_state["buy_disabled"])
			_buy.tooltip_text = str(shop_state["buy_tooltip"])
			_shop.text = str(shop_state["shop_text"])
		else:
			_gd_refresh_cards(preview)
		_rule.text = "Tonik otomatis memilih anggota dengan persentase HP terendah."
		for child in _party_rows.get_children():
			_party_rows.remove_child(child)
			child.queue_free()
		for i in rpg.catalog.ally_count():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var name_label := VfWidgets.label(str(rpg.catalog.ally(i).get("name", "Anggota")), 13, VfTheme.IVORY)
			name_label.custom_minimum_size = Vector2(88, 0)
			row.add_child(name_label)
			var bar := VfWidgets.hp_bar(rpg.party.hp[i], rpg.party.max_hp(i), VfTheme.accent_for(i), 5)
			bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(bar)
			row.add_child(VfWidgets.label("%d/%d" % [rpg.party.hp[i], rpg.party.max_hp(i)], 12, VfTheme.MUTED))
			_party_rows.add_child(row)

	func _gd_refresh_cards(preview: Dictionary) -> void:
		_count.text = "Tonik ×%d" % rpg.inventory.tonics
		_purse.text = "Koin %d · Tonik %d/%d · Peta %s" % [
			rpg.inventory.coins, rpg.inventory.tonics, rpg.inventory.max_tonics(),
			rpg.catalog.map_name(rpg.stage.map_id),
		]
		if int(preview["target"]) >= 0:
			_target.text = "Penerima: %s · HP %d/%d > %d (+%d)" % [
				preview["target_name"], preview["before"], preview["max"], preview["after"], preview["heal"],
			]
			_target_bar.max_value = maxi(1, int(preview["max"]))
			_target_bar.value = int(preview["before"])
		else:
			_target.text = "Penerima: tidak ada · semua anggota ber-HP penuh."
			_target_bar.max_value = 1
			_target_bar.value = 1
		var use_reason := str(preview["use_reason"])
		_use.disabled = use_reason != ""
		_use.tooltip_text = use_reason if use_reason != "" else "Pakai tonik pada anggota paling terluka."
		var shop: Dictionary = rpg.inventory.buy_preview()
		_buy.disabled = not bool(shop["can_buy"])
		_buy.tooltip_text = str(shop["buy_reason"]) if str(shop["buy_reason"]) != "" else "Beli tonik seharga %d koin." % int(shop["price"])
		_shop.text = str(shop["buy_reason"]) if str(shop["buy_reason"]) != "" else "Pedagang siap · harga %d koin · koin %d · tonik %d/%d." % [
			int(shop["price"]), int(shop["coins"]), int(shop["tonics"]), rpg.inventory.max_tonics(),
		]

	func _on_use() -> void:
		if menu != null:
			menu.cue("confirm")
		var result: Dictionary = rpg.use_tonic()
		if bool(result.get("ok", false)):
			_note.text = "Tonik dipakai: +%d HP untuk %s." % [int(result["heal"]), str(result["target_name"])]
			if menu != null:
				menu.status(_note.text)
		else:
			_note.text = str(result.get("reason", "Tidak bisa memakai tonik."))
			if menu != null:
				menu.status(_note.text)
		refresh()

	func _on_buy() -> void:
		if menu != null:
			menu.cue("confirm")
		var result: Dictionary = rpg.buy_tonic()
		if bool(result.get("ok", false)):
			_note.text = "Membeli tonik · koin tersisa %d." % int(result["coins"])
			if menu != null:
				menu.status(_note.text)
		else:
			_note.text = str(result.get("reason", "Tidak bisa membeli."))
			if menu != null:
				menu.status(_note.text)
		refresh()


class GearPage:
	extends VfPage

	const LAYOUT := preload("res://scenes/ui/pages/GearPage.tscn")

	var _member_bar: GridContainer
	var _current: Label
	var _options: VBoxContainer
	var _preview: Label
	var _compare: VBoxContainer
	var _confirm: Button
	var _cancel: Button
	var _talisman: Label
	var _talisman_options: HFlowContainer
	var _talisman_preview: Label
	var _talisman_confirm: Button
	var _candidate := -1
	var _talisman_candidate := -1
	var _tracked_ally := -1

	func page_title() -> String:
		return "Perlengkapan"

	## The scene root owns the gap between head and body, so mirror the page's
	## compact separation onto it (VfPage.set_compact only changes the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _scene is Control:
			(_scene as Control).add_theme_constant_override("separation", 6 if compact else 10)

	func build() -> void:
		var layout := LAYOUT.instantiate()
		add_child(layout)
		bind_layout(layout)
		add_head("gear", "Perlengkapan", "Bandingkan stat sebelum memasang.")
		_member_bar = member_bar()
		place_member_bar(_member_bar)
		add_scroll_body()
		_current = _part("BodyArea/BodyScroll/BodyColumn/Current") as Label
		_options = _part("BodyArea/BodyScroll/BodyColumn/Options") as VBoxContainer
		for i in rpg.catalog.equipment_count():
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
		_preview = _part("BodyArea/BodyScroll/BodyColumn/PreviewCard/Preview") as Label
		_compare = _part("BodyArea/BodyScroll/BodyColumn/Compare") as VBoxContainer
		_talisman = _part("BodyArea/BodyScroll/BodyColumn/Talisman") as Label
		_talisman_options = _part("BodyArea/BodyScroll/BodyColumn/TalismanOptions") as HFlowContainer
		for i in rpg.catalog.talisman_count():
			var chip := VfWidgets.chip(str(rpg.catalog.talisman_entry(i).get("name", "Talisman %d" % i)))
			var index := i
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_talisman_candidate = index
				refresh()
			)
			mark_focus(chip, "gear.talisman.%d" % i)
			chip.set_meta("vf_talisman", i)
			_talisman_options.add_child(chip)
		_talisman_preview = _part("BodyArea/BodyScroll/BodyColumn/TalismanPreview") as Label

		var actions := add_actions()
		_confirm = VfWidgets.button("Pasang", true)
		mark_focus(_confirm, "gear.confirm")
		_confirm.pressed.connect(_on_confirm)
		actions.add_child(_confirm)
		_talisman_confirm = VfWidgets.button("Pasang talisman")
		mark_focus(_talisman_confirm, "gear.talisman_confirm")
		_talisman_confirm.pressed.connect(_on_talisman_confirm)
		actions.add_child(_talisman_confirm)
		_cancel = VfWidgets.button("Batal")
		mark_focus(_cancel, "gear.cancel")
		_cancel.pressed.connect(func() -> void:
			if menu != null:
				menu.cue("back")
			_candidate = -1
			_talisman_candidate = -1
			refresh()
		)
		actions.add_child(_cancel)

	func refresh() -> void:
		if _confirm == null:
			return
		_sync_member_bar(_member_bar)
		var ally := data.selected_ally
		if _tracked_ally != ally:
			_tracked_ally = ally
			_candidate = -1
			_talisman_candidate = -1
		var current := int(rpg.party.equipped[ally])
		var candidate := _candidate if _candidate >= 0 else current
		var model: Dictionary = rpg.party.equipment_preview(ally, candidate)
		if ClassDB.class_exists("VvVfPagesData"):
			_current.text = str(ClassDB.class_call_static("VvVfPagesData", "gear_current_text", str(rpg.catalog.ally(ally).get("name", "Anggota")), str(rpg.catalog.equipment_entry(current).get("name", "-"))))
		else:
			_current.text = "Terpasang pada %s: %s" % [
				str(rpg.catalog.ally(ally).get("name", "Anggota")), str(rpg.catalog.equipment_entry(current).get("name", "-")),
			]
		for child in _options.get_children():
			if child is Button and child.has_meta("vf_item"):
				var button := child as Button
				var index := int(button.get_meta("vf_item"))
				if ClassDB.class_exists("VvVfPagesData"):
					button.text = str(ClassDB.class_call_static("VvVfPagesData", "gear_option_text", index, rpg.catalog.equipment_entry(index)))
				else:
					var bonus := ""
					if rpg.catalog.equipment_entry(index).get("atk_bonus", 0) != 0:
						bonus += " · +%d ATK" % int(rpg.catalog.equipment_entry(index).get("atk_bonus", 0))
					if rpg.catalog.equipment_entry(index).get("def_bonus", 0) != 0:
						bonus += " · +%d DEF" % int(rpg.catalog.equipment_entry(index).get("def_bonus", 0))
					button.text = str(rpg.catalog.equipment_entry(index).get("name", "Perlengkapan %d" % index)) + bonus
				button.set_pressed_no_signal(index == candidate)
		if ClassDB.class_exists("VvVfPagesData"):
			_preview.text = str(ClassDB.class_call_static("VvVfPagesData", "gear_preview_text", model))
		else:
			var delta_atk := int(model["delta"]["atk"])
			var delta_def := int(model["delta"]["def"])
			_preview.text = "Pratinjau %s: ATK %d > %d (%s%d) · DEF %d > %d (%s%d)" % [
				model["item"], model["now"]["atk"], model["preview"]["atk"], "+" if delta_atk >= 0 else "", delta_atk,
				model["now"]["def"], model["preview"]["def"], "+" if delta_def >= 0 else "", delta_def,
			]
			if not bool(model["changed"]):
				_preview.text += " Pilih item lain untuk membandingkan."
		for child in _compare.get_children():
			_compare.remove_child(child)
			child.queue_free()
		var base_stats: Dictionary = rpg.catalog.ally(ally).get("base_stats", {})
		_compare.add_child(VfWidgets.stat_row("HP", "%d/%d" % [rpg.party.hp[ally], rpg.party.max_hp(ally)]))
		_compare.add_child(VfWidgets.stat_row("ATK", "%d > %d" % [model["now"]["atk"], model["preview"]["atk"]], VfTheme.TEAL))
		_compare.add_child(VfWidgets.stat_row("DEF", "%d > %d" % [model["now"]["def"], model["preview"]["def"]], VfTheme.TEAL))
		_compare.add_child(VfWidgets.stat_row("SPD", str(base_stats.get("speed", 0.0))))
		var reason := str(model["reason"])
		if ClassDB.class_exists("VvVfPagesData"):
			_confirm.text = str(ClassDB.class_call_static("VvVfPagesData", "gear_confirm_text", model))
		else:
			_confirm.text = "Pasang %s" % model["item"] if bool(model["changed"]) else "Pasang"
		_confirm.disabled = reason != ""
		_confirm.tooltip_text = reason if reason != "" else "Pasang perlengkapan terpilih."
		_cancel.disabled = not bool(model["changed"]) and _talisman_candidate < 0

		var talisman_current := int(rpg.party.talisman)
		var talisman_candidate := _talisman_candidate if _talisman_candidate >= 0 else talisman_current
		var talisman_model: Dictionary = rpg.party.talisman_preview(talisman_candidate)
		if ClassDB.class_exists("VvVfPagesData"):
			_talisman.text = str(ClassDB.class_call_static("VvVfPagesData", "talisman_current_text", talisman_model))
		else:
			_talisman.text = "Terpasang: %s · %s" % [talisman_model["name"], talisman_model["effect"]]
		for child in _talisman_options.get_children():
			if child is Button and child.has_meta("vf_talisman"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_talisman")) == talisman_candidate)
		var talisman_reason := str(talisman_model["reason"])
		if ClassDB.class_exists("VvVfPagesData"):
			_talisman_preview.text = str(ClassDB.class_call_static("VvVfPagesData", "talisman_preview_text", talisman_model))
		else:
			_talisman_preview.text = "Pratinjau: %s · %s %s" % [
				talisman_model["name"], talisman_model["effect"],
				"· " + talisman_reason if talisman_reason != "" else "",
			]
		_talisman_confirm.disabled = talisman_reason != ""
		if ClassDB.class_exists("VvVfPagesData"):
			_talisman_confirm.text = str(ClassDB.class_call_static("VvVfPagesData", "talisman_confirm_text", talisman_model))
		else:
			_talisman_confirm.text = "Pasang %s" % talisman_model["name"] if bool(talisman_model["changed"]) else "Pasang talisman"
		_talisman_confirm.tooltip_text = talisman_reason if talisman_reason != "" else "Pasang talisman terpilih."

	func _on_confirm() -> void:
		if menu != null:
			menu.cue("confirm")
		var ally := data.selected_ally
		var target := _candidate if _candidate >= 0 else int(rpg.party.equipped[ally])
		var result: Dictionary = rpg.equip(ally, target)
		if not bool(result.get("ok", false)):
			if menu != null:
				menu.status(str(result.get("reason", "Tidak bisa memasang.")))
			return
		_candidate = -1
		if menu != null:
			menu.status("%s dipasang pada %s." % [
				str(rpg.catalog.equipment_entry(target).get("name", "-")), str(rpg.catalog.ally(ally).get("name", "Anggota")),
			])
		refresh()

	func _on_talisman_confirm() -> void:
		if menu != null:
			menu.cue("confirm")
		var target := _talisman_candidate if _talisman_candidate >= 0 else int(rpg.party.talisman)
		var result: Dictionary = rpg.set_talisman(target)
		if not bool(result.get("ok", false)):
			if menu != null:
				menu.status(str(result.get("reason", "Tidak bisa memasang talisman.")))
			return
		_talisman_candidate = -1
		if menu != null:
			menu.status("%s dipasang." % str(result.get("name", "Talisman")))
		refresh()


class JobsPage:
	extends VfPage

	const NO_JOB := 255
	const LAYOUT := preload("res://scenes/ui/pages/JobsPage.tscn")

	var _member_bar: GridContainer
	var _summary: Label
	var _secondary_label: Label
	var _mastery: Label
	var _job_view_chips: HFlowContainer
	var _skills: VBoxContainer
	var _skill_detail: Label
	var _learn: Button
	var _job_options: HFlowContainer
	var _job_confirm: Button
	var _job_hint: Label
	var _skill_candidate := -1
	var _job_candidate := -1
	var _job_view := -1
	var _tracked_ally := -1

	func page_title() -> String:
		return "Skill & Job"

	## The scene root owns the gap between head and body, so mirror the page's
	## compact separation onto it (VfPage.set_compact only changes the page).
	func set_compact(compact: bool) -> void:
		super.set_compact(compact)
		if _scene is Control:
			(_scene as Control).add_theme_constant_override("separation", 6 if compact else 10)

	func build() -> void:
		var layout := LAYOUT.instantiate()
		add_child(layout)
		bind_layout(layout)
		add_head("jobs", "Skill & Job", "Pohon skill, JP, dan job sekunder.")
		_member_bar = member_bar()
		place_member_bar(_member_bar)
		add_scroll_body()
		_summary = _part("BodyArea/BodyScroll/BodyColumn/Summary") as Label
		_secondary_label = _part("BodyArea/BodyScroll/BodyColumn/SecondaryLabel") as Label
		_mastery = _part("BodyArea/BodyScroll/BodyColumn/Mastery") as Label
		_job_view_chips = _part("BodyArea/BodyScroll/BodyColumn/JobViewChips") as HFlowContainer
		_skills = _part("BodyArea/BodyScroll/BodyColumn/Skills") as VBoxContainer
		_skill_detail = _part("BodyArea/BodyScroll/BodyColumn/SkillDetail") as Label
		var actions := add_actions()
		_learn = VfWidgets.button("Pelajari skill", true)
		mark_focus(_learn, "jobs.learn")
		_learn.pressed.connect(_on_learn)
		actions.add_child(_learn)

		_job_options = _part("BodyArea/BodyScroll/BodyColumn/JobOptions") as HFlowContainer
		var job_actions := _part("BodyArea/BodyScroll/BodyColumn/JobActions") as HBoxContainer
		_job_confirm = VfWidgets.button("Pasang job sekunder", true)
		mark_focus(_job_confirm, "jobs.job_confirm")
		_job_confirm.pressed.connect(_on_job_confirm)
		job_actions.add_child(_job_confirm)
		_job_hint = _part("BodyArea/BodyScroll/BodyColumn/JobHint") as Label

	func refresh() -> void:
		if _learn == null:
			return
		_sync_member_bar(_member_bar)
		var ally := data.selected_ally
		if _tracked_ally != ally:
			_tracked_ally = ally
			_job_view = int(rpg.party.primary_job(ally))
			_skill_candidate = -1
			_job_candidate = -1
			_rebuild_job_view_chips()
			_rebuild_job_options()
		var job := _job_view if _job_view >= 0 else int(rpg.party.primary_job(ally))
		var progress := rpg.party.jobs
		var mask := int(progress.learned[ally][job])
		if ClassDB.class_exists("VvVfPagesData"):
			_summary.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_summary_text", rpg.catalog.job_name(job), progress.level(ally, job), int(progress.jp[ally][job]), progress.max_jp(), progress.spent_jp(job, mask), progress.available_jp(ally, job)))
		else:
			_summary.text = "Utama: %s · Lv %d · JP %d/%d · terpakai %d · tersisa %d" % [
				rpg.catalog.job_name(job), progress.level(ally, job), int(progress.jp[ally][job]),
				progress.max_jp(), progress.spent_jp(job, mask), progress.available_jp(ally, job),
			]
		var secondary := int(rpg.party.secondary[ally])
		if ClassDB.class_exists("VvVfPagesData"):
			_secondary_label.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_secondary_text", rpg.catalog.job_name(secondary), secondary != NO_JOB))
		else:
			_secondary_label.text = ("Sekunder: %s" % rpg.catalog.job_name(secondary)) if secondary != NO_JOB else "Sekunder: tidak ada"
		var mastery_id := rpg.catalog.mastery_skill_for(job)
		var mastery_name := str(rpg.catalog.skill_by_id(mastery_id).get("name", mastery_id))
		if ClassDB.class_exists("VvVfPagesData"):
			_mastery.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_mastery_text", rpg.catalog.job_name(job), progress.mastery_threshold(), mastery_name, progress.is_mastered(ally, job), int(progress.jp[ally][job])))
		else:
			_mastery.text = "Mastery %s pada %d JP: %s%s" % [
				rpg.catalog.job_name(job), progress.mastery_threshold(), mastery_name,
				" · terbuka" if progress.is_mastered(ally, job) else " · %d JP lagi" % maxi(0, progress.mastery_threshold() - int(progress.jp[ally][job])),
			]
		_sync_job_view_chips()
		_sync_skill_rows(ally, job)
		var accessible := rpg.party.accessible_jobs(ally).has(job)
		if _skill_candidate >= 0:
			var state: Dictionary = progress.skill_state(ally, job, _skill_candidate)
			var reason_text := _reason_text(state)
			if ClassDB.class_exists("VvVfPagesData"):
				_skill_detail.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_skill_detail", state, accessible))
				_learn.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_learn_text", state))
				_learn.tooltip_text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_learn_tooltip", state, accessible))
			else:
				_skill_detail.text = "Terpilih: %s · %s · %d AP · daya %d. %s" % [
					state["name"], state["kind"], int(state["ap_cost"]), int(state["power"]),
					reason_text if accessible else "Job ini bukan job utama/sekolah: hanya bisa dilihat.",
				]
				_learn.text = "Pelajari %s" % state["name"]
				_learn.tooltip_text = reason_text if accessible else "Job ini bukan job utama/sekolah."
			_learn.disabled = not (bool(state["available"]) and accessible)
		else:
			_skill_detail.text = "Pilih satu skill untuk melihat pratinjau biaya dan prasyarat."
			_learn.disabled = true
			_learn.text = "Pelajari skill"
		_sync_job_options(ally)
		var current_secondary := int(rpg.party.secondary[ally])
		var target := _job_candidate if _job_candidate >= 0 else current_secondary
		_job_confirm.disabled = target == current_secondary
		if ClassDB.class_exists("VvVfPagesData"):
			var target_name := "" if target == NO_JOB else str(rpg.catalog.job_name(target))
			_job_confirm.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_confirm_text", target_name, target != current_secondary, target == NO_JOB))
			_job_hint.text = str(ClassDB.class_call_static("VvVfPagesData", "jobs_job_hint", _job_confirm.disabled))
		else:
			if target != current_secondary:
				_job_confirm.text = "Lepas job sekunder" if target == NO_JOB else "Pasang %s" % rpg.catalog.job_name(target)
			else:
				_job_confirm.text = "Pasang job sekunder"
			_job_hint.text = "Pilih job lain di atas untuk memasang." if _job_confirm.disabled else ""

	func _reason_text(state: Dictionary) -> String:
		if ClassDB.class_exists("VvVfPagesData"):
			return str(ClassDB.class_call_static("VvVfPagesData", "reason_text", state))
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
		for child in _job_view_chips.get_children():
			_job_view_chips.remove_child(child)
			child.queue_free()
		for j in rpg.catalog.job_count():
			var chip := VfWidgets.chip(rpg.catalog.job_name(j))
			var index := j
			chip.pressed.connect(func() -> void:
				if menu != null:
					menu.cue("select")
				_job_view = index
				_skill_candidate = -1
				refresh()
			)
			mark_focus(chip, "jobs.view.%d" % j)
			chip.set_meta("vf_job_view", j)
			_job_view_chips.add_child(chip)

	func _sync_job_view_chips() -> void:
		for child in _job_view_chips.get_children():
			if child is Button and child.has_meta("vf_job_view"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_job_view")) == _job_view)

	func _rebuild_skill_rows() -> void:
		for child in _skills.get_children():
			_skills.remove_child(child)
			child.queue_free()

	func _sync_skill_rows(ally: int, job: int) -> void:
		var tree: Array = rpg.catalog.job_tree(job)
		if _skills.get_child_count() != tree.size():
			_rebuild_skill_rows()
			for i in tree.size():
				var row := VfWidgets.button("", false, 34)
				row.alignment = HORIZONTAL_ALIGNMENT_LEFT
				row.toggle_mode = true
				row.clip_text = true
				var index := i
				row.pressed.connect(func() -> void:
					if menu != null:
						menu.cue("select")
					_skill_candidate = index
					refresh()
				)
				mark_focus(row, "jobs.skill.%d" % i)
				row.set_meta("vf_skill", i)
				_skills.add_child(row)
		for i in tree.size():
			var state: Dictionary = rpg.party.jobs.skill_state(ally, job, i)
			var row := _skills.get_child(i) as Button
			if row == null:
				continue
			row.text = "%s · %s" % [state.get("name", "?"), _reason_text(state)]
			row.tooltip_text = "%s · %d AP · daya %d" % [state.get("kind", ""), int(state.get("ap_cost", 0)), int(state.get("power", 0))]
			row.set_pressed_no_signal(i == _skill_candidate)
			# Batch D icon: matched by the skill's stable id, never by filename.
			# The Button stays a native control; the icon is a theme-able property.
			var skill: Dictionary = state.get("skill", {})
			var icon := Vol2IconMap.icon_texture(Vol2IconMap.icon_for_skill(str(skill.get("stable_id", ""))))
			row.icon = icon
			if icon != null:
				row.add_theme_constant_override("icon_max_width", 22)

	func _rebuild_job_options() -> void:
		for child in _job_options.get_children():
			_job_options.remove_child(child)
			child.queue_free()
		for option in rpg.party.secondary_options(data.selected_ally):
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

	func _sync_job_options(ally: int) -> void:
		var target := _job_candidate if _job_candidate >= 0 else int(rpg.party.secondary[ally])
		for child in _job_options.get_children():
			if child is Button and child.has_meta("vf_job"):
				(child as Button).set_pressed_no_signal(int((child as Button).get_meta("vf_job")) == target)

	func _on_learn() -> void:
		if _skill_candidate < 0:
			return
		if menu != null:
			menu.cue("confirm")
		var result: Dictionary = rpg.learn_skill(data.selected_ally, _job_view, _skill_candidate)
		if bool(result.get("ok", false)):
			if menu != null:
				menu.status("%s dipelajari · sisa %d JP." % [str(result["name"]), int(result["remaining"])])
		else:
			if menu != null:
				menu.status(str(result.get("reason", "Tidak bisa mempelajari skill.")))
		refresh()

	func _on_job_confirm() -> void:
		if menu != null:
			menu.cue("confirm")
		var target := _job_candidate if _job_candidate >= 0 else int(rpg.party.secondary[data.selected_ally])
		var result: Dictionary = rpg.set_secondary(data.selected_ally, target)
		if bool(result.get("ok", false)):
			if menu != null:
				menu.status("%s memakai job sekunder %s." % [
					str(rpg.catalog.ally(data.selected_ally).get("name", "Anggota")), str(result["name"]),
				])
			_job_candidate = -1
			_rebuild_after_secondary.call_deferred()
		elif menu != null:
			menu.status(str(result.get("reason", "Tidak bisa memasang job.")))

	func _rebuild_after_secondary() -> void:
		_rebuild_job_options()
		_rebuild_job_view_chips()
		refresh()
