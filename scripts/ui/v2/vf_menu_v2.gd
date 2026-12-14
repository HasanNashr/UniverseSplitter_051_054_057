class_name VfMenuV2
extends Control
## Vector Flow V2 presentation prototype (independent from the legacy shell).
##
## Reuses the gameplay services (VfData for menu data, RpgSession through the
## party page) and the existing page identifiers, but owns its own composition:
## navigation on the left, information in the middle, character artwork on the
## right, contextual meta without a solid header bar. The legacy menu stays the
## functional fallback and is untouched.
##
## Editor-first: every static element is a node in VectorFlowMenuV2.tscn; this
# script only fills data, switches pages and runs interruptible tweens.
##
## Port ke Rust (gdext): VvVfMenuV2 memegang keputusan murni (angka layout
## responsif, pemetaan cue audio, teks meta header); node, tween, fokus, dan
## audio tetap di sini. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

## Emitted when the prototype closes, matching the legacy menu contract so the
## field can unpause with either presentation.
signal closed

const RustBridge = preload("res://core/rust_bridge.gd")

@export var reduced_motion := false
@export var artwork_switch_time := 0.22
@export var entrance_time := 0.32
## Desktop center column ends here in character and hybrid compositions.
@export_range(0.5, 0.9, 0.01) var character_split := 0.69
@export_range(0.5, 0.95, 0.01) var hybrid_split := 0.81
@export var character_pages: Array[String] = ["party", "gear"]
@export var hybrid_pages: Array[String] = ["inventory", "jobs"]

var data: VfData
var rpg: RpgSession
var _nav: VfNavigationV2
var _page_host: Control
var _page_scroll: ScrollContainer
var _hub: Control
var _party: VfPartyV2
var _inventory: VfInventoryV2
var _settings: VfSettingsV2
var _journal: VfJournalV2
var _map: VfMapV2
var _gear: VfGearV2
var _jobs: VfJobsV2
var _save: VfSaveV2
## Menu cue audio, toggled from the settings page (same stream as legacy).
var audio_enabled := true
var _pages: Dictionary = {}
var _art: TextureRect
var _art_name: Label
var _art_role: Label
var _meta_location: Label
var _meta_slot: Label
var _meta_supplies: Label
var _objective: Label
var _hub_title: Label
var _hub_party: VBoxContainer
var _transitions: VfTransitionsV2
var _art_tween: Tween
var _entrance_tween: Tween
var _page_tween: Tween
var _close_tween: Tween
var _text_scale := 1.0
var _qa_snapshot_callback: JavaScriptObject
var _open := false
var _current := ""


func _ready() -> void:
	_text_scale = VfTheme.session_text_scale
	reduced_motion = reduced_motion or VfTheme.session_reduced_motion
	# Same pause-menu contract as the legacy shell.
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	data = VfData.shared()
	rpg = RpgSession.shared()
	rpg.changed.connect(_refresh_meta)
	var close_button := get_node_or_null("CloseMenu") as Button
	if close_button != null:
		close_button.pressed.connect(close)
	_nav = get_node_or_null("Navigation") as VfNavigationV2
	_page_scroll = get_node_or_null("Content/PageScroll") as ScrollContainer
	_page_host = get_node_or_null("Content/PageScroll/PageHost") as Control
	_hub = get_node_or_null("Content/Hub") as Control
	_art = get_node_or_null("Artwork/Illustration") as TextureRect
	_art_name = get_node_or_null("Artwork/Name") as Label
	_art_role = get_node_or_null("Artwork/Role") as Label
	_meta_location = get_node_or_null("Meta/MetaLocation") as Label
	_meta_slot = get_node_or_null("Meta/MetaSlot") as Label
	_meta_supplies = get_node_or_null("Meta/MetaSupplies") as Label
	_objective = get_node_or_null("Content/Hub/Objective") as Label
	_hub_title = get_node_or_null("Content/Hub/HubTitle") as Label
	_hub_party = get_node_or_null("Content/Hub/HubParty") as VBoxContainer
	_transitions = get_node_or_null("Transitions") as VfTransitionsV2
	if _nav != null:
		_nav.page_selected.connect(show_page)
	if _page_host != null:
		_party = _page_host.get_node_or_null("VectorFlowPartyV2") as VfPartyV2
		if _party == null:
			_party = preload("res://scenes/ui/v2/VectorFlowPartyV2.tscn").instantiate() as VfPartyV2
		_party.member_selected.connect(select_character)
		if _party.get_parent() == null:
			_page_host.add_child(_party)
		_inventory = _page_host.get_node_or_null("VectorFlowInventoryV2") as VfInventoryV2
		if _inventory == null:
			_inventory = preload("res://scenes/ui/v2/pages/VectorFlowInventoryV2.tscn").instantiate() as VfInventoryV2
		if _inventory.get_parent() == null:
			_page_host.add_child(_inventory)
		_inventory.menu_cue = cue
		_inventory.state_changed.connect(_refresh_meta)
		_settings = _page_host.get_node_or_null("VectorFlowSettingsV2") as VfSettingsV2
		if _settings == null:
			_settings = preload("res://scenes/ui/v2/pages/VectorFlowSettingsV2.tscn").instantiate() as VfSettingsV2
		_settings.menu = self
		if _settings.get_parent() == null:
			_page_host.add_child(_settings)
		_settings.sync_reduced_motion()
		_journal = _page_host.get_node_or_null("VectorFlowJournalV2") as VfJournalV2
		if _journal == null:
			_journal = preload("res://scenes/ui/v2/pages/VectorFlowJournalV2.tscn").instantiate() as VfJournalV2
		if _journal.get_parent() == null:
			_page_host.add_child(_journal)
		_map = _page_host.get_node_or_null("VectorFlowMapV2") as VfMapV2
		if _map == null:
			_map = preload("res://scenes/ui/v2/pages/VectorFlowMapV2.tscn").instantiate() as VfMapV2
		if _map.get_parent() == null:
			_page_host.add_child(_map)
		_gear = _page_host.get_node_or_null("VectorFlowGearV2") as VfGearV2
		if _gear == null:
			_gear = preload("res://scenes/ui/v2/pages/VectorFlowGearV2.tscn").instantiate() as VfGearV2
		_gear.menu = self
		if _gear.get_parent() == null:
			_page_host.add_child(_gear)
		_jobs = _page_host.get_node_or_null("VectorFlowJobsV2") as VfJobsV2
		if _jobs == null:
			_jobs = preload("res://scenes/ui/v2/pages/VectorFlowJobsV2.tscn").instantiate() as VfJobsV2
		_jobs.menu = self
		if _jobs.get_parent() == null:
			_page_host.add_child(_jobs)
		_save = _page_host.get_node_or_null("VectorFlowSaveV2") as VfSaveV2
		if _save == null:
			_save = preload("res://scenes/ui/v2/pages/VectorFlowSaveV2.tscn").instantiate() as VfSaveV2
		_save.menu = self
		if _save.get_parent() == null:
			_page_host.add_child(_save)
		_pages = {"party": _party, "inventory": _inventory, "settings": _settings, "journal": _journal, "map": _map, "gear": _gear, "jobs": _jobs, "save": _save}
		for key in _pages:
			(_pages[key] as Control).visible = false
	resized.connect(_apply_layout)
	_apply_layout()
	_refresh_meta()
	show_page("party")
	open()
	if OS.has_feature("web") and OS.has_feature("qa_bridge"):
		_qa_snapshot_callback = JavaScriptBridge.create_callback(_qa_snapshot)
		JavaScriptBridge.get_interface("window").__vvV2Snapshot = _qa_snapshot_callback


## Shows the prototype again (also used by the reopen-after-close test).
func open() -> void:
	if _open:
		return
	_open = true
	if _close_tween != null and _close_tween.is_valid():
		_close_tween.kill()
	show()
	cue("open")
	_apply_layout()
	if _nav != null:
		_nav.focus_first()
	if _transitions != null:
		_transitions.play_in()
	_play_entrance()


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if _settings != null:
		_settings.sync_reduced_motion()
	if _transitions != null:
		_transitions.reduced_motion = value
		if value and _open:
			_transitions.play_in()
	if _nav != null:
		_nav.reduced_motion = value
	if value and _art != null and _art.material is ShaderMaterial:
		if _art_tween != null and _art_tween.is_valid():
			_art_tween.kill()
		(_art.material as ShaderMaterial).set_shader_parameter("progress", 1.0)


## Q/E switch characters on the party page; Esc closes the prototype with the
## same wipe. Only prompts that really work are advertised in the footer.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if not _open:
		return
	if key.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if _current != "party" and _current != "gear" and _current != "jobs":
		return
	var vf := VfData.shared()
	var count := maxi(1, vf.ally_count())
	if key.physical_keycode == KEY_Q:
		select_character(posmod(vf.selected_ally - 1, count))
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_E:
		select_character(posmod(vf.selected_ally + 1, count))
		get_viewport().set_input_as_handled()


func close() -> void:
	if not _open:
		return
	_open = false
	cue("back")
	if _uses_reduced_motion() or _transitions == null:
		_finish_close()
		return
	_transitions.play_out()
	_close_tween = create_tween()
	_close_tween.tween_interval(_transitions.duration_out)
	_close_tween.tween_callback(_finish_close)


func _finish_close() -> void:
	hide()
	if get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
		VfTheme.sync_window_scale(get_window())
	closed.emit()


## Compatibility entry point for callers of the legacy menu API.
func goto_page(page_name: String, _options: Dictionary = {}) -> void:
	show_page(page_name)


func show_page(page_name: String) -> void:
	var changed_page := _current != page_name
	_current = page_name
	if changed_page:
		_apply_layout()
	if _nav != null:
		_nav.set_active(page_name)
	var target := _pages.get(page_name) as Control
	var has_page := target != null
	if _hub != null:
		_hub.visible = not has_page
	if _hub_title != null and not has_page and _nav != null:
		_hub_title.text = str(_nav.page_labels.get(page_name, page_name)).to_upper()
	for key in _pages:
		(_pages[key] as Control).visible = key == page_name
	if _page_host != null:
		_page_host.visible = has_page
	if _objective != null and data != null:
		_objective.text = data.main_quest_text() if data.has_method("main_quest_text") else ""
	if _hub_party != null and not has_page:
		_refresh_hub_party()
	if _party != null and page_name == "party":
		_party.show_character(VfData.shared().selected_ally)
	if _inventory != null and page_name == "inventory":
		_inventory.refresh()
	if _journal != null and page_name == "journal":
		_journal.refresh()
	if _map != null and page_name == "map":
		_map.refresh()
	if _gear != null and page_name == "gear":
		_gear.refresh()
	if _jobs != null and page_name == "jobs":
		_jobs.refresh()
	if _save != null and page_name == "save":
		_save.refresh()
	_refresh_meta()
	_refresh_artwork()
	if changed_page and _page_scroll != null:
		_page_scroll.scroll_vertical = 0
	if changed_page and _page_host != null and has_page:
		_animate_page_switch(target)


## Character switching for the party page: updates the artwork and the page.
func select_character(index: int) -> void:
	var vf := VfData.shared()
	if index == vf.selected_ally:
		if _party != null and _current == "party":
			_party.show_character(index)
		return
	vf.select_ally(index)
	if _party != null:
		_party.show_character(index)
	if _gear != null and _current == "gear":
		_gear.refresh()
	if _jobs != null and _current == "jobs":
		_jobs.refresh()
	_refresh_artwork()
	_refresh_meta()


func refresh_context() -> void:
	_refresh_meta()


func _refresh_meta() -> void:
	if data == null:
		return
	if not ClassDB.class_exists("VvVfMenuV2"):
		_gd_refresh_meta()
		return
	var coins := int(rpg.inventory.coins) if rpg != null else data.coins
	var tonics := int(rpg.inventory.tonics) if rpg != null else data.tonics
	var texts: Dictionary = ClassDB.class_call_static("VvVfMenuV2", "meta_texts", rpg.catalog.map_name(rpg.stage.map_id), rpg.current_slot, coins, tonics)
	if _meta_location != null:
		_meta_location.text = str(texts["location"])
	if _meta_slot != null:
		_meta_slot.text = str(texts["slot"])
	if _meta_supplies != null:
		# Live values from the RPG session: the VfData snapshot is only filled
		# when the world syncs it, so a menu action would leave the header stale.
		_meta_supplies.text = str(texts["supplies"])


func _refresh_artwork() -> void:
	if data == null or _art == null or not (_art.get_parent() as Control).visible:
		return
	var index := clampi(data.selected_ally, 0, maxi(0, data.ally_count() - 1))
	_art.texture = data.menu_illustration(index)
	if _art_name != null:
		_art_name.text = data.ally_name(index).to_upper()
	if _art_role != null:
		_art_role.text = data.ally_role(index)
	# Diagonal wipe: the shader progress runs 0 -> 1 on every switch.
	var material := _art.material as ShaderMaterial
	if material != null:
		if _art_tween != null and _art_tween.is_valid():
			_art_tween.kill()
		if reduced_motion or VfMotion.prefers_reduced_motion():
			material.set_shader_parameter("progress", 1.0)
		else:
			material.set_shader_parameter("progress", 0.0)
			_art_tween = create_tween()
			_art_tween.tween_method(func(value: float) -> void:
				material.set_shader_parameter("progress", value), 0.0, 1.0, artwork_switch_time)


func _animate_page_switch(target: Control) -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	for page in _pages.values():
		(page as Control).modulate.a = 1.0
	if reduced_motion or VfMotion.prefers_reduced_motion():
		target.modulate.a = 1.0
		return
	target.modulate.a = 0.0
	_page_tween = create_tween()
	_page_tween.tween_property(target, "modulate:a", 1.0, 0.18)


func _play_entrance() -> void:
	if reduced_motion or VfMotion.prefers_reduced_motion():
		return
	if _entrance_tween != null and _entrance_tween.is_valid():
		_entrance_tween.kill()
	if _nav != null:
		_nav.position.x -= 18.0
		_entrance_tween = create_tween()
		_entrance_tween.tween_property(_nav, "position:x", _nav.position.x + 18.0, entrance_time)


## Responsive layout: below 900 px the decorative artwork column yields its
## space to the information column; below 560 px (phone portrait) the
## navigation moves to a top rail so the page keeps a full-width column.
func _apply_layout() -> void:
	if not ClassDB.class_exists("VvVfMenuV2"):
		_gd_apply_layout()
		return
	# Same responsive contract as the legacy menu: on phone-sized windows the
	# project scale is compensated so 1 logical px = 1 physical px, which makes
	# the compact branch actually reachable in the web build.
	if _open and visible and get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
		var factor := VfTheme.responsive_scale_factor() * _text_scale
		if not is_equal_approx(get_window().content_scale_factor, factor):
			get_window().content_scale_factor = factor
	var width := size.x
	var state: Dictionary = ClassDB.class_call_static("VvVfMenuV2", "layout_state", width, _current, RustBridge.plain(_pages.keys()), RustBridge.plain(character_pages), RustBridge.plain(hybrid_pages), character_split, hybrid_split)
	var compact := bool(state["compact"])
	var narrow := bool(state["narrow"])
	var character_layout := bool(state["character_layout"])
	var split := float(state["split"])
	var art := get_node_or_null("Artwork") as Control
	if art != null:
		var art_was_visible := art.visible
		art.visible = bool(state["art_visible"])
		art.anchor_left = split
		art.offset_top = float(state["art_offset_top"])
		art.modulate.a = float(state["art_alpha"])
		var caption := art.get_node_or_null("CaptionSurface") as Control
		if caption != null:
			caption.visible = bool(state["caption_visible"])
		if _art_name != null:
			_art_name.visible = character_layout
		if _art_role != null:
			_art_role.visible = character_layout
		if art.visible and not art_was_visible:
			_refresh_artwork()
	var nav := get_node_or_null("Navigation") as VfNavigationV2
	if nav != null:
		nav.set_compact(compact, narrow)
		nav.offset_left = float(state["nav_offset_left"])
		nav.offset_right = float(state["nav_offset_right"])
		nav.offset_top = float(state["nav_offset_top"])
		# The rail is anchored to the bottom in the scene; in the narrow top-rail
		# layout the bottom anchor is dropped so offset_bottom is a real height.
		nav.anchor_bottom = float(state["nav_anchor_bottom"])
		nav.offset_bottom = float(state["nav_offset_bottom"])
	var content := get_node_or_null("Content") as Control
	if content != null:
		content.offset_left = float(state["content_offset_left"])
		content.offset_top = float(state["content_offset_top"])
		content.anchor_right = split
		content.offset_right = float(state["content_offset_right"])
		content.offset_bottom = float(state["content_offset_bottom"])
	var rail_divider := get_node_or_null("Background/CoordV") as Control
	if rail_divider != null:
		rail_divider.visible = bool(state["rail_divider_visible"])
		rail_divider.offset_left = float(state["rail_divider_left"])
		rail_divider.offset_right = rail_divider.offset_left + 1.0
	var header_divider := get_node_or_null("Background/CoordH") as Control
	if header_divider != null:
		header_divider.offset_top = float(state["header_divider_top"])
		header_divider.offset_bottom = header_divider.offset_top + 1.0
	var brand := get_node_or_null("Brand/BrandTitle") as Label
	if brand != null:
		brand.add_theme_font_size_override("font_size", int(state["brand_font"]))
	var close_button := get_node_or_null("CloseMenu") as Button
	if close_button != null:
		close_button.offset_left = float(state["close_offset_left"])
	var meta := get_node_or_null("Meta") as Control
	if meta != null:
		meta.offset_left = float(state["meta_offset_left"])
		meta.offset_right = float(state["meta_offset_right"])
		meta.offset_top = float(state["meta_offset_top"])
		meta.offset_bottom = float(state["meta_offset_bottom"])
		(meta as HBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN if bool(state["meta_alignment_begin"]) else BoxContainer.ALIGNMENT_END
	var brand_box := get_node_or_null("Brand") as Control
	if brand_box != null:
		brand_box.offset_left = float(state["brand_offset_left"])
	var brand_subtitle := get_node_or_null("Brand/BrandSub") as Label
	if brand_subtitle != null:
		brand_subtitle.visible = bool(state["brand_sub_visible"])
	var meta_slot := get_node_or_null("Meta/MetaSlot") as Control
	if meta_slot != null:
		meta_slot.visible = bool(state["meta_slot_visible"])
	var hints := get_node_or_null("Hints") as Label
	if hints != null:
		hints.visible = bool(state["hints_visible"])
	# The page titles are authored at display size; at phone width they are
	# overridden (never edited in the scene) so the longest one still fits.
	for key in _pages:
		var page := _pages[key] as Control
		if page == null:
			continue
		var title := page.get_node_or_null("PageTitle") as Label
		if title != null:
			title.add_theme_font_size_override("font_size", int(state["page_title_font"]))


## Compact party status for the pause menu: real HP from the RPG session.
func _refresh_hub_party() -> void:
	if _hub_party == null or rpg == null or data == null:
		return
	for child in _hub_party.get_children():
		_hub_party.remove_child(child)
		child.queue_free()
	for i in data.ally_count():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := Label.new()
		name_label.text = data.ally_name(i)
		name_label.add_theme_font_size_override("font_size", 20)
		name_label.add_theme_color_override("font_color", Color("f1e9d8"))
		var role := Label.new()
		role.text = data.ally_role(i)
		role.add_theme_font_size_override("font_size", 13)
		role.add_theme_color_override("font_color", Color("94a8ab"))
		var hp := Label.new()
		hp.text = _hub_hp_text(int(rpg.party.hp[i]), int(rpg.party.max_hp(i)))
		hp.add_theme_font_size_override("font_size", 16)
		hp.add_theme_color_override("font_color", Color("37cdbc"))
		hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(name_label)
		row.add_child(role)
		row.add_child(hp)
		_hub_party.add_child(row)


## --- Settings services ---------------------------------------------------

## One cue per semantic action; the same AudioService stream as the legacy menu.
func cue(kind: String) -> void:
	if not audio_enabled:
		return
	if not ClassDB.class_exists("VvVfMenuV2"):
		_gd_cue(kind)
		return
	var sound := str(ClassDB.class_call_static("VvVfMenuV2", "cue_audio", kind))
	match sound:
		"menu_open", "menu_cancel", "menu_confirm", "menu_move":
			AudioService.cue(sound)
		_:
			AudioService.click()


func apply_reduced_motion(value: bool) -> void:
	VfTheme.session_reduced_motion = value
	set_reduced_motion(value)


func set_audio_enabled(value: bool) -> void:
	audio_enabled = value


func apply_text_scale(value: float) -> void:
	VfTheme.session_text_scale = value
	_text_scale = value
	_apply_layout.call_deferred()


func _exit_tree() -> void:
	if _qa_snapshot_callback != null:
		JavaScriptBridge.get_interface("window").__vvV2Snapshot = null


# Query only, so observing the paused menu needs no production frame loop.
func _qa_snapshot(_args: Array) -> void:
	var rects := {}
	var controls := {}
	var dialog: String = ""
	for child in find_children("*", "Control", true, false):
		var control := child as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		var window := control.get_window()
		if window != get_window():
			rect.position += Vector2(window.position)
		var key := str(control.name)
		rects[key] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
		if control is Button:
			controls[key] = {"text": control.text, "disabled": control.disabled, "pressed": control.button_pressed}
		elif control is Label:
			controls[key] = {"text": control.text}
	var dialog_buttons := {}
	for child in find_children("*", "ConfirmationDialog", true, false):
		var modal := child as ConfirmationDialog
		if not modal.visible:
			continue
		dialog = modal.title
		for button in [modal.get_ok_button(), modal.get_cancel_button()]:
			var rect: Rect2 = button.get_global_rect()
			rect.position += Vector2(modal.position)
			dialog_buttons[button.text] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
	var focused := get_viewport().gui_get_focus_owner()
	var viewport_size := get_viewport_rect().size
	var payload := {
		"page": _current, "rects": rects, "controls": controls, "vp": [viewport_size.x, viewport_size.y],
		"focus": str(focused.name) if focused != null else "",
		"selected": data.selected_ally, "party": rpg.party.to_dict(),
		"inventory": {"coins": rpg.inventory.coins, "tonics": rpg.inventory.tonics},
		"slot": rpg.current_slot, "dialog": dialog, "dialog_buttons": dialog_buttons,
		"fps": Engine.get_frames_per_second(), "scale": get_window().content_scale_factor,
		"scroll": _page_scroll.scroll_vertical,
	}
	JavaScriptBridge.eval("window.__vvV2 = %s;" % JSON.stringify(payload))


func _uses_reduced_motion() -> bool:
	return reduced_motion or VfMotion.prefers_reduced_motion()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _hub_hp_text(hp: int, max_hp: int) -> String:
	if ClassDB.class_exists("VvVfMenuV2"):
		return str(ClassDB.class_call_static("VvVfMenuV2", "hub_hp_text", hp, max_hp))
	return "HP %d/%d" % [hp, max_hp]


func _gd_cue(kind: String) -> void:
	match kind:
		"open":
			AudioService.cue("menu_open")
		"back":
			AudioService.cue("menu_cancel")
		"confirm":
			AudioService.cue("menu_confirm")
		"select":
			AudioService.cue("menu_move")
		_:
			AudioService.click()


func _gd_refresh_meta() -> void:
	if data == null:
		return
	if _meta_location != null:
		_meta_location.text = rpg.catalog.map_name(rpg.stage.map_id).to_upper()
	if _meta_slot != null:
		_meta_slot.text = "SLOT %d" % rpg.current_slot
	if _meta_supplies != null:
		# Live values from the RPG session: the VfData snapshot is only filled
		# when the world syncs it, so a menu action would leave the header stale.
		var coins := int(rpg.inventory.coins) if rpg != null else data.coins
		var tonics := int(rpg.inventory.tonics) if rpg != null else data.tonics
		_meta_supplies.text = "%d KOIN  ·  %d TONIK" % [coins, tonics]


func _gd_apply_layout() -> void:
	# Same responsive contract as the legacy menu: on phone-sized windows the
	# project scale is compensated so 1 logical px = 1 physical px, which makes
	# the compact branch actually reachable in the web build.
	if _open and visible and get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_DISABLED:
		var factor := VfTheme.responsive_scale_factor() * _text_scale
		if not is_equal_approx(get_window().content_scale_factor, factor):
			get_window().content_scale_factor = factor
	var width := size.x
	var compact := width < 900.0
	var narrow := width < 560.0
	var very_narrow := width < 320.0
	var character_layout := character_pages.has(_current) or not _pages.has(_current)
	var hybrid_layout := hybrid_pages.has(_current)
	var split := 1.0
	if not compact:
		if character_layout:
			split = character_split
		elif hybrid_layout:
			split = hybrid_split
	var art := get_node_or_null("Artwork") as Control
	if art != null:
		var art_was_visible := art.visible
		art.visible = split < 1.0
		art.anchor_left = split
		art.offset_top = 112.0 if character_layout else 176.0
		art.modulate.a = 1.0 if character_layout else 0.62
		var caption := art.get_node_or_null("CaptionSurface") as Control
		if caption != null:
			caption.visible = character_layout
		if _art_name != null:
			_art_name.visible = character_layout
		if _art_role != null:
			_art_role.visible = character_layout
		if art.visible and not art_was_visible:
			_refresh_artwork()
	var nav := get_node_or_null("Navigation") as VfNavigationV2
	if nav != null:
		nav.set_compact(compact, narrow)
		nav.offset_left = 12.0 if narrow else (16.0 if compact else 40.0)
		nav.offset_right = (width - 12.0) if narrow else (226.0 if compact else 270.0)
		nav.offset_top = 78.0 if narrow else (96.0 if compact else 128.0)
		# The rail is anchored to the bottom in the scene; in the narrow top-rail
		# layout the bottom anchor is dropped so offset_bottom is a real height.
		nav.anchor_bottom = 0.0 if narrow else 1.0
		nav.offset_bottom = 218.0 if narrow else -70.0
	var content := get_node_or_null("Content") as Control
	if content != null:
		content.offset_left = 12.0 if narrow else (250.0 if compact else 300.0)
		content.offset_top = 228.0 if narrow else (96.0 if compact else 128.0)
		content.anchor_right = split
		content.offset_right = -12.0 if narrow else -24.0
		content.offset_bottom = -12.0 if narrow else -60.0
	var rail_divider := get_node_or_null("Background/CoordV") as Control
	if rail_divider != null:
		rail_divider.visible = not narrow
		rail_divider.offset_left = 238.0 if compact else 286.0
		rail_divider.offset_right = rail_divider.offset_left + 1.0
	var header_divider := get_node_or_null("Background/CoordH") as Control
	if header_divider != null:
		header_divider.offset_top = 72.0 if narrow else (84.0 if compact else 112.0)
		header_divider.offset_bottom = header_divider.offset_top + 1.0
	var brand := get_node_or_null("Brand/BrandTitle") as Label
	if brand != null:
		brand.add_theme_font_size_override("font_size", 18 if very_narrow else (24 if compact else 34))
	var close_button := get_node_or_null("CloseMenu") as Button
	if close_button != null:
		close_button.offset_left = -82.0 if very_narrow else -104.0
	var meta := get_node_or_null("Meta") as Control
	if meta != null:
		meta.offset_left = 12.0 - width if narrow else (-405.0 if compact else -565.0)
		meta.offset_right = -12.0 if narrow else -121.0
		meta.offset_top = 56.0 if narrow else 20.0
		meta.offset_bottom = 78.0 if narrow else 42.0
		(meta as HBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN if narrow else BoxContainer.ALIGNMENT_END
	var brand_box := get_node_or_null("Brand") as Control
	if brand_box != null:
		brand_box.offset_left = 12.0 if narrow else 40.0
	var brand_subtitle := get_node_or_null("Brand/BrandSub") as Label
	if brand_subtitle != null:
		brand_subtitle.visible = not very_narrow
	var meta_slot := get_node_or_null("Meta/MetaSlot") as Control
	if meta_slot != null:
		meta_slot.visible = not compact
	var hints := get_node_or_null("Hints") as Label
	if hints != null:
		hints.visible = not narrow
	# The page titles are authored at display size; at phone width they are
	# overridden (never edited in the scene) so the longest one still fits.
	for key in _pages:
		var page := _pages[key] as Control
		if page == null:
			continue
		var title := page.get_node_or_null("PageTitle") as Label
		if title != null:
			title.add_theme_font_size_override("font_size", 28 if very_narrow else (34 if narrow else 46))
