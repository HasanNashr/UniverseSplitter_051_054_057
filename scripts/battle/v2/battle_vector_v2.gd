extends PanelContainer
## Scalar comparisons from the combat read model. Combat skills do not carry
## position vectors or operands, so this view plots only their actual values.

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
			_show_comparison("Normal", int(preview["normal"]), "Tepat", int(preview["precise"]))
		"heal":
			_render_heal(preview, allies)
		"guard":
			_title.text = guard_title
			_explanation.text = guard_explanation
			_show_comparison("Normal", int(preview["normal"]), "Tangkis", int(preview["guarded"]))
		_:
			hide()


func _render_heal(preview: Dictionary, allies: Array) -> void:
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
	_show_comparison("HP kini", ally.hp, "HP pulih", ally.hp + int(preview["amount"]), ally.max_hp)


func _show_comparison(before_caption: String, before: int, after_caption: String, after: int, cap := 0) -> void:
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
