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

## Emitted when the prototype closes, matching the legacy menu contract so the
## field can unpause with either presentation.
signal closed

@export var reduced_motion := false
@export var artwork_switch_time := 0.22
@export var entrance_time := 0.32

var data: VfData
var rpg: RpgSession
var _nav: VfNavigationV2
var _page_host: Control
var _hub: Control
var _party: VfPartyV2
var _inventory: VfInventoryV2
var _settings: VfSettingsV2
var _journal: VfJournalV2
var _map: VfMapV2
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
var _open := false
var _current := ""


func _ready() -> void:
	# Same pause-menu contract as the legacy shell.
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	print("[V2] _ready nodes_ok=", get_node_or_null("Navigation") != null, " visible=", visible)
	data = VfData.shared()
	rpg = RpgSession.shared()
	_nav = get_node_or_null("Navigation") as VfNavigationV2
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
		_party = preload("res://scenes/ui/v2/VectorFlowPartyV2.tscn").instantiate() as VfPartyV2
		_page_host.add_child(_party)
		_inventory = preload("res://scenes/ui/v2/pages/VectorFlowInventoryV2.tscn").instantiate() as VfInventoryV2
		_page_host.add_child(_inventory)
		_inventory.state_changed.connect(_refresh_meta)
		_settings = preload("res://scenes/ui/v2/pages/VectorFlowSettingsV2.tscn").instantiate() as VfSettingsV2
		_settings.menu = self
		_page_host.add_child(_settings)
		_journal = preload("res://scenes/ui/v2/pages/VectorFlowJournalV2.tscn").instantiate() as VfJournalV2
		_page_host.add_child(_journal)
		_map = preload("res://scenes/ui/v2/pages/VectorFlowMapV2.tscn").instantiate() as VfMapV2
		_page_host.add_child(_map)
		_pages = {"party": _party, "inventory": _inventory, "settings": _settings, "journal": _journal, "map": _map}
		for key in _pages:
			(_pages[key] as Control).visible = false
	resized.connect(_apply_layout)
	_apply_layout()
	_refresh_meta()
	show_page("party")
	open()


## Shows the prototype again (also used by the reopen-after-close test).
func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	print("[V2] open(); size=", size, " paused=", get_tree().paused if is_inside_tree() else "no-tree")
	if _transitions != null:
		_transitions.play_in()
	_play_entrance()


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value


## Q/E switch characters on the party page; Esc closes the prototype with the
## same wipe. Only prompts that really work are advertised in the footer.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if _current != "party":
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
	if _transitions != null:
		_transitions.play_out()
	var tween := create_tween()
	tween.tween_interval(0.24)
	tween.tween_callback(_finish_close)


func _finish_close() -> void:
	hide()
	closed.emit()


## Opens one of the existing page identifiers. Only the party page has a V2
## composition; the others keep the legacy menu and say so in the hub copy.
## Legacy-compatible entry point (the shared capture/test tooling calls it).
func goto_page(page_name: String, _options: Dictionary = {}) -> void:
	show_page(page_name)


func show_page(page_name: String) -> void:
	_current = page_name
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
	if _hub_party != null:
		_refresh_hub_party()
	if _party != null and page_name == "party":
		_party.show_character(VfData.shared().selected_ally)
	if _inventory != null and page_name == "inventory":
		_inventory.refresh()
	if _journal != null and page_name == "journal":
		_journal.refresh()
	if _map != null and page_name == "map":
		_map.refresh()
	_refresh_meta()
	_refresh_artwork()
	if _page_host != null and has_page:
		_animate_page_switch(_page_host)


## Character switching for the party page: updates the artwork and the page.
func select_character(index: int) -> void:
	var vf := VfData.shared()
	if index == vf.selected_ally:
		return
	vf.select_ally(index)
	if _party != null:
		_party.show_character(index)
	_refresh_artwork()
	_refresh_meta()


func _refresh_meta() -> void:
	if data == null:
		return
	if _meta_location != null:
		_meta_location.text = "KAMPUNG VEKTOR"
	if _meta_slot != null:
		_meta_slot.text = "SLOT 1"
	if _meta_supplies != null:
		# Live values from the RPG session: the VfData snapshot is only filled
		# when the world syncs it, so a menu action would leave the header stale.
		var coins := int(rpg.inventory.coins) if rpg != null else data.coins
		var tonics := int(rpg.inventory.tonics) if rpg != null else data.tonics
		_meta_supplies.text = "%d KOIN  ·  %d TONIK" % [coins, tonics]


func _refresh_artwork() -> void:
	if data == null or _art == null:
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
	if target == null:
		return
	if reduced_motion or VfMotion.prefers_reduced_motion():
		target.modulate.a = 1.0
		target.position.x = 0.0
		return
	target.modulate.a = 0.0
	target.position.x = 14.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(target, "modulate:a", 1.0, 0.18)
	tween.tween_property(target, "position:x", 0.0, 0.18)


func _play_entrance() -> void:
	if reduced_motion or VfMotion.prefers_reduced_motion():
		return
	if _entrance_tween != null and _entrance_tween.is_valid():
		_entrance_tween.kill()
	if _nav != null:
		_nav.position.x -= 18.0
		_entrance_tween = create_tween()
		_entrance_tween.tween_property(_nav, "position:x", _nav.position.x + 18.0, entrance_time)


## Compact layout below 900 px: the decorative artwork column yields the space
## to the information column; labels stay at full readable size.
func _apply_layout() -> void:
	var compact := size.x < 900.0
	var art := get_node_or_null("Artwork") as Control
	if art != null:
		art.visible = not compact
	var content := get_node_or_null("Content") as Control
	if content != null:
		content.offset_left = 250.0 if compact else 300.0
		content.anchor_right = 1.0 if compact else 0.58
		content.offset_right = -16.0
	var nav := get_node_or_null("Navigation") as VfNavigationV2
	if nav != null:
		nav.offset_left = 16.0 if compact else 40.0
		nav.offset_right = 226.0 if compact else 270.0
		nav.offset_top = 96.0 if compact else 128.0
		nav.set_compact(compact)
	if content != null:
		content.offset_top = 96.0 if compact else 128.0
	var brand := get_node_or_null("Brand/BrandTitle") as Label
	if brand != null:
		brand.add_theme_font_size_override("font_size", 24 if compact else 34)
	var meta := get_node_or_null("Meta") as Control
	if meta != null:
		meta.offset_left = -300.0 if compact else -460.0
	var meta_slot := get_node_or_null("Meta/MetaSlot") as Control
	if meta_slot != null:
		meta_slot.visible = not compact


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
		hp.text = "HP %d/%d" % [int(rpg.party.hp[i]), int(rpg.party.max_hp(i))]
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
func cue(_kind: String) -> void:
	if audio_enabled:
		AudioService.click()


func apply_reduced_motion(value: bool) -> void:
	set_reduced_motion(value)


func set_audio_enabled(value: bool) -> void:
	audio_enabled = value


func apply_text_scale(value: float) -> void:
	get_window().content_scale_factor = value
	_apply_layout.call_deferred()
