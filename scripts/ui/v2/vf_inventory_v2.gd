class_name VfInventoryV2
extends VBoxContainer
## Vector Flow V2 inventory page.
##
## Presentation only: it reads RpgSession like the legacy page and calls the
## same public services (use_preview, use_tonic, buy_preview, buy_tonic) - no
## game rule is reimplemented. Sample values are authored in the scene for the
## editor; `refresh()` fills the real data at runtime.

## Emitted after an action changes party/inventory state (HUD refresh).
signal state_changed

@export var supplies_row_min_width := 560.0

var rpg: RpgSession
var _supplies: BoxContainer
var _count: Label
var _purse: Label
var _target: Label
var _target_gauge: ProgressBar
var _current_gauge: ProgressBar
var _rule: Label
var _shop: Label
var _party_rows: VBoxContainer
var _use: Button
var _buy: Button
var _note: Label


func _ready() -> void:
	_supplies = get_node_or_null("Supplies") as BoxContainer
	_count = get_node_or_null("Supplies/ItemCard/ItemRow/StockBadge/Count") as Label
	_purse = get_node_or_null("Purse") as Label
	_target = get_node_or_null("Supplies/TargetCard/Details/Target") as Label
	_target_gauge = get_node_or_null("Supplies/TargetCard/Details/Gauge/TargetGauge") as ProgressBar
	_current_gauge = get_node_or_null("Supplies/TargetCard/Details/Gauge/CurrentGauge") as ProgressBar
	_rule = get_node_or_null("Supplies/TargetCard/Details/Rule") as Label
	_shop = get_node_or_null("Shop") as Label
	_party_rows = get_node_or_null("PartyRows") as VBoxContainer
	_use = get_node_or_null("Actions/Use") as Button
	_buy = get_node_or_null("Actions/Buy") as Button
	_note = get_node_or_null("Note") as Label
	if _use != null:
		_use.pressed.connect(_on_use)
	if _buy != null:
		_buy.pressed.connect(_on_buy)
	if _supplies != null:
		resized.connect(_layout_supplies)
		_layout_supplies()
	rpg = RpgSession.shared()
	refresh()


func _layout_supplies() -> void:
	_supplies.vertical = size.x < supplies_row_min_width


func refresh() -> void:
	if rpg == null or _use == null:
		return
	var preview: Dictionary = rpg.inventory.use_preview(rpg.party)
	_count.text = "%d / %d" % [rpg.inventory.tonics, rpg.inventory.max_tonics()]
	_count.tooltip_text = "Jumlah tonik / kapasitas"
	_purse.text = "%d koin  ·  %s" % [rpg.inventory.coins, rpg.catalog.map_name(rpg.stage.map_id)]
	if int(preview["target"]) >= 0:
		_target.text = "%s  ·  %d → %d/%d HP  (+%d)" % [
			preview["target_name"], preview["before"], preview["after"], preview["max"], preview["heal"],
		]
		_target_gauge.max_value = maxi(1, int(preview["max"]))
		_target_gauge.value = int(preview["after"])
		_current_gauge.max_value = _target_gauge.max_value
		_current_gauge.value = int(preview["before"])
	else:
		_target.text = "Semua anggota ber-HP penuh."
		_target_gauge.max_value = 1
		_target_gauge.value = 1
		_current_gauge.max_value = 1
		_current_gauge.value = 1
	var use_reason := str(preview["use_reason"])
	_use.disabled = use_reason != ""
	_use.tooltip_text = use_reason if use_reason != "" else "Pakai tonik pada anggota paling terluka."
	_rule.visible = int(preview["target"]) >= 0
	var shop: Dictionary = rpg.inventory.buy_preview()
	_buy.disabled = not bool(shop["can_buy"])
	_buy.tooltip_text = str(shop["buy_reason"]) if str(shop["buy_reason"]) != "" else "Beli tonik seharga %d koin." % int(shop["price"])
	_shop.text = str(shop["buy_reason"]) if str(shop["buy_reason"]) != "" else "Pedagang siap  ·  %d koin per tonik" % int(shop["price"])
	for child in _party_rows.get_children():
		_party_rows.remove_child(child)
		child.queue_free()
	for i in rpg.catalog.ally_count():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var name_label := Label.new()
		name_label.text = str(rpg.catalog.ally(i).get("name", "Anggota"))
		name_label.custom_minimum_size = Vector2(64, 0)
		name_label.add_theme_font_size_override("font_size", 16)
		name_label.add_theme_color_override("font_color", Color("f1e9d8"))
		row.add_child(name_label)
		var bar := ProgressBar.new()
		bar.max_value = maxi(1, rpg.party.max_hp(i))
		bar.value = rpg.party.hp[i]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", _target_gauge.get_theme_stylebox("background"))
		bar.add_theme_stylebox_override("fill", _current_gauge.get_theme_stylebox("fill"))
		row.add_child(bar)
		var hp := Label.new()
		hp.text = "%d/%d" % [rpg.party.hp[i], rpg.party.max_hp(i)]
		hp.custom_minimum_size.x = 54
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp.add_theme_font_size_override("font_size", 14)
		hp.add_theme_color_override("font_color", Color("94a8ab"))
		row.add_child(hp)
		_party_rows.add_child(row)


func _on_use() -> void:
	var result: Dictionary = rpg.use_tonic()
	_note.text = "+%d HP untuk %s." % [int(result["heal"]), str(result["target_name"])] if bool(result.get("ok", false)) else str(result.get("reason", "Tidak bisa memakai tonik."))
	_note.add_theme_color_override("font_color", Color("75dfc9") if bool(result.get("ok", false)) else Color("f6b692"))
	_note.show()
	if menu_cue.is_valid():
		menu_cue.call("confirm")
	refresh()
	state_changed.emit()


func _on_buy() -> void:
	var result: Dictionary = rpg.buy_tonic()
	_note.text = "Tonik dibeli · %d koin tersisa." % int(result["coins"]) if bool(result.get("ok", false)) else str(result.get("reason", "Tidak bisa membeli."))
	_note.add_theme_color_override("font_color", Color("75dfc9") if bool(result.get("ok", false)) else Color("f6b692"))
	_note.show()
	if menu_cue.is_valid():
		menu_cue.call("confirm")
	refresh()
	state_changed.emit()


## Optional audio cue hook; the V2 menu assigns its cue function.
var menu_cue: Callable
