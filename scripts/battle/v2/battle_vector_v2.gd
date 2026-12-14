extends PanelContainer
## Scalar comparisons from the combat read model. Combat skills do not carry
## position vectors or operands, so this view plots only their actual values.
##
## Port ke Rust (gdext): render() meminta model tampilan dari VvBattleVectorV2
## bila ekstensi dimuat; jika tidak, memakai implementasi GDScript asli (_gd_).

const RustBridge = preload("res://core/rust_bridge.gd")

const RUST_CLASS := "VvBattleVectorV2"

@export_group("Preview copy")
@export var damage_title := "PRAKIRAAN DAMAGE"
@export var damage_explanation := "Timing tepat menambah 25% daya sebelum bonus Break."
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
		return
	_gd_render(snapshot, allies)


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
