extends PanelContainer
## Damage comparisons and optional vector breakdown from the combat snapshot.
##
## Port ke Rust (gdext): render() meminta model tampilan dari VvBattleVectorV2
## bila ekstensi dimuat; jika tidak, memakai implementasi GDScript asli (_gd_).

const RustBridge = preload("res://core/rust_bridge.gd")

const RUST_CLASS := "VvBattleVectorV2"
const MODE_NAMES: Array[String] = ["Resultan", "Skalar", "Hasil kali titik", "Proyeksi"]
static var introduction_seen := false

var _mode := -1
var _vector: Dictionary = {}
var _context := ""

@export_group("Preview copy")
@export var damage_title := "PRAKIRAAN DAMAGE"
@export var damage_explanation := "Timing tepat menambah 25% daya sebelum bonus Break."
@export_multiline var vector_explanation := "%s + %s×%s\nResultan R = %s\nR · n = %s\nBonus arah +%d daya"
@export var healing_title := "PEMULIHAN · %s"
@export var healing_explanation := "Otomatis memilih anggota hidup dengan rasio HP terendah."
@export var no_healing_recipient := "Semua anggota yang masih aktif ber-HP penuh."
@export var guard_title := "DAMAGE MASUK"
@export var guard_explanation := "Tangkis membagi dua damage masuk. Minimum 1 HP."

@onready var _title: Label = %Title
@onready var _comparison: GridContainer = %Comparison
@onready var _base_caption: Label = %BaseCaption
@onready var _base_bar: ProgressBar = %BaseBar
@onready var _base_value: Label = %BaseValue
@onready var _final_caption: Label = %FinalCaption
@onready var _final_bar: ProgressBar = %FinalBar
@onready var _final_value: Label = %FinalValue
@onready var _explanation: Label = %Explanation
@onready var _mode_button: Button = get_node_or_null("%VectorMode")
@onready var _diagram = get_node_or_null("%VectorDiagram")
@onready var _caption: Label = get_node_or_null("%VectorCaption")
@onready var _first_use: Control = get_node_or_null("%FirstUse")
@onready var _dismiss: Button = get_node_or_null("%DismissHint")


func _ready() -> void:
	if _mode_button != null:
		_mode_button.pressed.connect(_cycle_mode)
	if _dismiss != null:
		_dismiss.pressed.connect(_dismiss_introduction)
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_dismiss_introduction()


func _dismiss_introduction() -> void:
	if _first_use != null:
		if _dismiss != null and _dismiss.has_focus() and _mode_button != null and _mode_button.is_visible_in_tree():
			_mode_button.grab_focus()
		_first_use.hide()


func render(snapshot: Dictionary, allies: Array) -> void:
	if ClassDB.class_exists(RUST_CLASS):
		var preview: Variant = snapshot.get("preview")
		var skills: Array = snapshot.get("skills", [])
		var costs: Array = []
		for skill in skills:
			costs.append(int(skill["cost"]))
		var summaries: Array = []
		for ally in allies:
			summaries.append({"name": ally.name, "hp": ally.hp, "max_hp": ally.max_hp})
		var plan: Dictionary = ClassDB.class_call_static(
			RUST_CLASS,
			"render_plan",
			str(snapshot.get("phase", "")),
			int(snapshot.get("selected", -1)),
			int(snapshot.get("ap", 0)),
			preview if preview is Dictionary else {},
			RustBridge.plain(costs),
			RustBridge.plain(summaries),
			_copy_strings())
		_apply_plan(plan)
	else:
		_gd_render(snapshot, allies)
	var current: Variant = snapshot.get("preview")
	var vector: Dictionary = {}
	var context := ""
	if visible and current is Dictionary and current.has("vector"):
		var v: Dictionary = current.vector
		vector = v
		context = _context_hint(snapshot, v)
		_explanation.text = vector_explanation % [
			_pair(v.field), str(v.scalar).trim_suffix(".0"), _pair(v.skill),
			_pair(v.result), String.num(v.signed, 3).trim_suffix(".0"), v.bonus,
		] + _synergy_text(v)
		if not introduction_seen and _first_use != null and is_visible_in_tree():
			introduction_seen = true
			_first_use.show()
	if vector != _vector or context != _context:
		_vector = vector
		_context = context
		if _vector.is_empty():
			_mode = -1
			_dismiss_introduction()
		_update_diagram()


func _cycle_mode() -> void:
	_dismiss_introduction()
	_mode = _mode + 1 if _mode + 1 < MODE_NAMES.size() else -1
	_update_diagram()


func _update_diagram() -> void:
	if _mode_button == null or _diagram == null or _caption == null:
		return
	var expanded := not _vector.is_empty() and _mode >= 0
	_mode_button.visible = not _vector.is_empty()
	_mode_button.text = "%d/4 %s" % [_mode + 1, MODE_NAMES[_mode]] if expanded else "Diagram vektor"
	_explanation.visible = not expanded
	_diagram.visible = expanded
	_caption.visible = expanded
	if expanded:
		_caption.text = _diagram.configure(_mode, _vector) + _synergy_text(_vector) + _context


func _context_hint(snapshot: Dictionary, v: Dictionary) -> String:
	var hint := ""
	match v.get("formation", ""):
		"brace":
			hint = "\nKuncup mengubah sumbu n. Bakar memulihkannya."
		"current":
			hint = "\nArus balik mengubah medan F. Racun meredamnya."
		"vortex":
			hint = "\nPusaran mengubah medan F dan mengarahkan n ke sumbu Y. Racun atau Break memulihkan profil awal."
	if snapshot.get("broken", false):
		hint += "\nBreak aktif memperbesar damage."
	elif int(snapshot.get("weak", 0)) != 0:
		hint += "\nKelemahan yang cocok menambah tekanan Break."
	if snapshot.get("burn", 0) > 0 or snapshot.get("poison", 0) > 0:
		hint += "\nBakar dan Racun mengurangi HP saat giliran musuh."
	return hint


func _synergy_text(vector: Dictionary) -> String:
	var extra := int(vector.get("synergy_damage", 0))
	match vector.get("synergy", ""):
		"poison":
			return "\nRacun · +%d daya" % extra if extra > 0 else "\nSinergi perlu racun dan arah sejalan."
		"broken":
			return "\nBreak · +%d daya" % extra if extra > 0 else "\nSinergi perlu Break aktif dan arah sejalan."
		"pressure":
			var pressure := int(vector.get("synergy_pressure", 0))
			return "\nArah sejalan · +%d Break" % pressure if pressure > 0 else "\nBonus Break perlu arah sejalan dan ruang pada bar."
	return ""


func _pair(v: Vector2) -> String:
	return "(%s,%s)" % [String.num(v.x, 3).trim_suffix(".0"), String.num(v.y, 3).trim_suffix(".0")]


func _copy_strings() -> Dictionary:
	return {
		"damage_title": damage_title,
		"damage_explanation": damage_explanation,
		"healing_title": healing_title,
		"healing_explanation": healing_explanation,
		"no_healing_recipient": no_healing_recipient,
		"guard_title": guard_title,
		"guard_explanation": guard_explanation,
	}


func _apply_plan(plan: Dictionary) -> void:
	if not bool(plan.get("visible", false)):
		hide()
		return
	_title.text = str(plan.get("title", ""))
	_explanation.text = str(plan.get("explanation", ""))
	if bool(plan.get("comparison_visible", false)):
		var comparison: Dictionary = plan["comparison"]
		_base_caption.text = str(comparison["before_caption"])
		_base_bar.max_value = int(comparison["scale_max"])
		_base_bar.value = int(comparison["before"])
		_base_value.text = str(comparison["before_text"])
		_final_caption.text = str(comparison["after_caption"])
		_final_bar.max_value = int(comparison["scale_max"])
		_final_bar.value = int(comparison["after"])
		_final_value.text = str(comparison["after_text"])
		_comparison.show()
	else:
		_comparison.hide()
	show()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_render(snapshot: Dictionary, allies: Array) -> void:
	var preview: Variant = snapshot.get("preview")
	var skills: Array = snapshot.get("skills", [])
	var selected := int(snapshot.get("selected", -1))
	if snapshot.get("phase") != "menu" or not preview is Dictionary \
			or selected < 0 or selected >= skills.size() \
			or int(skills[selected]["cost"]) > int(snapshot["ap"]):
		hide()
		return
	match preview.get("kind"):
		"damage":
			_title.text = damage_title
			_explanation.text = damage_explanation
			_gd_show_comparison("Normal", int(preview["normal"]), "Tepat", int(preview["precise"]))
		"heal":
			_gd_render_heal(preview, allies)
		"guard":
			_title.text = guard_title
			_explanation.text = guard_explanation
			_gd_show_comparison("Normal", int(preview["normal"]), "Tangkis", int(preview["guarded"]))
		_:
			hide()


func _gd_render_heal(preview: Dictionary, allies: Array) -> void:
	var target := int(preview["target"])
	if target < 0 or target >= allies.size():
		_title.text = healing_title % "HP"
		_explanation.text = no_healing_recipient
		_comparison.hide()
		show()
		return
	var ally: BattleState.AllyState = allies[target]
	_title.text = healing_title % ally.name
	_explanation.text = healing_explanation
	_gd_show_comparison("HP kini", ally.hp, "HP pulih", ally.hp + int(preview["amount"]), ally.max_hp)


func _gd_show_comparison(before_caption: String, before: int, after_caption: String, after: int, cap := 0) -> void:
	var scale_max := maxi(1, maxi(cap, maxi(before, after)))
	_base_caption.text = before_caption
	_base_bar.max_value = scale_max
	_base_bar.value = before
	_base_value.text = "%d/%d" % [before, cap] if cap > 0 else str(before)
	_final_caption.text = after_caption
	_final_bar.max_value = scale_max
	_final_bar.value = after
	_final_value.text = "%d/%d" % [after, cap] if cap > 0 else str(after)
	_comparison.show()
	show()
