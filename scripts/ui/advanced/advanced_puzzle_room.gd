extends Control
## Authored room interface for the Sprint 04 vault and Sprint 05 mirror.
## The problem data is editable in the scene Inspector. Only the validated
## transition is emitted to the world, which owns progression and saving.

signal closed
signal solved(kind: String)

const MatrixLab = preload("res://core/math_model/matrix_lab.gd")
const EPS := MatrixLab.EPS

@export_group("Brankas")
@export var vault_matrix: Array = [[0.0, 2.0, 0.0], [1.0, 3.0, 0.0], [0.0, 1.0, 1.0]]
@export_group("Ruang Cermin")
@export var mirror_matrix: Array = [[2.0, 1.0], [1.0, 2.0]]
@export var incident_vector: Array = [2.0, -1.0]
@export var control_matrix: Array = [[1.0, 3.0], [2.0, 1.0]]
@export var right_matrix: Array = [[0.0, 1.0], [1.0, 0.0]]
@export_group("Presentation")
@export var laser_duration := 0.55

var kind := "vault"
var completed := false
var _configured := false
var _closing := false
var _beam_progress := 0.0
var _beam_vector := Vector2.ZERO
var _beam_tween: Tween
var _fields: Array[LineEdit] = []
var _font_factor := 1.0

@onready var _vault: Control = %VaultForm
@onready var _mirror: Control = %MirrorForm
@onready var _vault_stage: Control = %VaultStage
@onready var _mirror_stage: Control = %MirrorStage
@onready var _feedback: Label = %Feedback
@onready var _submit_button: Button = %Submit
@onready var _close_button: Button = %Dismiss
@onready var _body: BoxContainer = %Body
@onready var _scroll: ScrollContainer = %BodyScroll


func _ready() -> void:
	_submit_button.pressed.connect(submit)
	_close_button.pressed.connect(_close)
	resized.connect(_layout)
	_mirror_stage.resized.connect(_update_beam)
	# Exploration V2 already applies the selected text scale to the entire
	# window. Scale the authored fonts only by the remainder here.
	var window_text_scale := maxf(1.0, get_window().content_scale_factor / VfTheme.responsive_scale_factor())
	_font_factor = maxf(1.0, VfTheme.session_text_scale / window_text_scale)
	_apply_text_scale(self, _font_factor)
	_layout()


func setup(puzzle_kind: String, already_completed: bool) -> void:
	kind = puzzle_kind
	completed = already_completed
	_configured = true
	var is_vault := kind == "vault"
	_vault.visible = is_vault
	_mirror.visible = not is_vault
	_vault_stage.visible = is_vault
	_mirror_stage.visible = not is_vault
	%RoomName.text = "B1   Brankas Determinan" if is_vault else "L2   Ruang Cermin"
	%SectionName.text = "LABORATORIUM MATRIKS" if is_vault else "PUNCAK MENARA"
	%ProblemTitle.text = "Determinan dan invers" if is_vault else "Transformasi linear"
	%Operation.text = "A · A⁻¹ = I" if is_vault else "Av   /   AMB"
	%VaultPrompt.text = "A = " + _format_matrix(vault_matrix)
	%MirrorPrompt.text = "A = %s     v = %s\nM = %s     B = %s" % [
		_format_matrix(mirror_matrix), str(incident_vector),
		_format_matrix(control_matrix), _format_matrix(right_matrix)]
	_fields.clear()
	var field_order: Array = ["Det", "I11", "I12", "I13", "I21", "I22", "I23", "I31", "I32", "I33"] if is_vault else ["VX", "VY", "T11", "T12", "T21", "T22"]
	for field_name in field_order:
		var field := get_node("%" + field_name) as LineEdit
		_fields.append(field)
		field.text = ""
		field.editable = not completed
		field.add_theme_color_override("font_uneditable_color", VfTheme.IVORY)
	if completed:
		_restore_verified_fields()
	_refresh_completion(false)
	if not completed and _is_compact():
		# Start at the problem statement. Focusing an input immediately would
		# scroll the statement and instrument out of the compact viewport.
		_scroll.grab_focus.call_deferred()
	elif not completed:
		_fields[0].grab_focus.call_deferred()
	else:
		_close_button.grab_focus.call_deferred()
	_scroll.set_deferred("scroll_vertical", 0)


func answer_fields() -> Array[LineEdit]:
	return _fields.duplicate()


func submit() -> bool:
	if not _configured or completed:
		return false
	var values: Array = []
	for field in _fields:
		var raw := field.text.strip_edges()
		if not raw.is_valid_float() or not is_finite(raw.to_float()):
			_show_error("Isi semua komponen dengan bilangan valid. Gunakan titik desimal.")
			field.grab_focus()
			return false
		values.append(raw.to_float())
	if kind == "vault":
		var determinant: Variant = MatrixLab.det_obe(vault_matrix)
		var inverse: Variant = MatrixLab.inverse_gauss_jordan(vault_matrix)
		if determinant == null or inverse == null or not _near(values[0], determinant):
			_show_error("Determinan atau invers belum tepat. Periksa kembali perhitungan.")
			return false
		var supplied := [values.slice(1, 4), values.slice(4, 7), values.slice(7, 10)]
		var product: Variant = MatrixLab.multiply(vault_matrix, supplied)
		if not _matrix_near(supplied, inverse) or not _matrix_near(product, [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]):
			_show_error("Determinan atau invers belum tepat. Periksa kembali perhitungan.")
			return false
	elif kind == "mirror":
		var direction: Variant = _mirror_direction()
		var transformed: Variant = MatrixLab.apply_matrix_operator(mirror_matrix, control_matrix, right_matrix)
		var supplied := [values.slice(2, 4), values.slice(4, 6)]
		if direction == null or not _matrix_near([values.slice(0, 2)], [direction]) or not _matrix_near(supplied, transformed):
			_show_error("Arah atau hasil operator belum tepat. Periksa urutan perkalian matriks.")
			return false
	else:
		return false
	completed = true
	_refresh_completion(true)
	_close_button.grab_focus()
	_scroll.scroll_vertical = 0
	solved.emit(kind)
	return true


func _restore_verified_fields() -> void:
	# A completed room may be viewed after a load. Its verified result can
	# be reconstructed from the authored problem without storing solutions.
	var values: Array = []
	var matrix: Variant
	if kind == "vault":
		var determinant: Variant = MatrixLab.det_obe(vault_matrix)
		matrix = MatrixLab.inverse_gauss_jordan(vault_matrix)
		if determinant == null:
			return
		values.append(determinant)
	else:
		var direction: Variant = _mirror_direction()
		matrix = MatrixLab.apply_matrix_operator(mirror_matrix, control_matrix, right_matrix)
		if not direction is Array:
			return
		values.append_array(direction)
	if not matrix is Array:
		return
	for row in matrix:
		values.append_array(row)
	if values.size() == _fields.size():
		for i in range(values.size()):
			_fields[i].text = str(values[i])


func _mirror_direction() -> Variant:
	if mirror_matrix.size() != 2 or not mirror_matrix[0] is Array or not mirror_matrix[1] is Array:
		return null
	if mirror_matrix[0].size() != 2 or mirror_matrix[1].size() != 2:
		return null
	return MatrixLab.apply_linear_transform(
		[mirror_matrix[0][0], mirror_matrix[1][0]], [mirror_matrix[0][1], mirror_matrix[1][1]], incident_vector)


func _near(got: Variant, expected: Variant) -> bool:
	return absf(float(got) - float(expected)) <= EPS


func _matrix_near(got: Variant, expected: Variant) -> bool:
	if not got is Array or not expected is Array or got.size() != expected.size():
		return false
	for i in range(got.size()):
		if not got[i] is Array or not expected[i] is Array or got[i].size() != expected[i].size():
			return false
		for j in range(got[i].size()):
			if not _near(got[i][j], expected[i][j]):
				return false
	return true


func _format_matrix(matrix: Array) -> String:
	var rows: PackedStringArray = []
	for row in matrix:
		var entries: PackedStringArray = []
		for value in row:
			entries.append(str(value))
		rows.append("[" + ", ".join(entries) + "]")
	return "[" + ", ".join(rows) + "]"


func _show_error(message: String) -> void:
	_feedback.text = message
	_feedback.add_theme_color_override("font_color", VfTheme.DANGER)


func _refresh_completion(animate: bool) -> void:
	var is_vault := kind == "vault"
	var pending := "Brankas terkunci" if is_vault else "Reseptor tidak aktif"
	var accepted := "Brankas terbuka" if is_vault else "Reseptor aktif"
	%InstrumentStatus.text = accepted if completed else pending
	%InstrumentStatus.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.GOLD)
	%NextRoom.text = ("Akses B2 terbuka" if is_vault else "Akses L3 terbuka") if completed else ("Akses B2 terkunci" if is_vault else "Akses L3 terkunci")
	%NextRoom.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.MUTED)
	%VaultClosed.visible = not completed
	%VaultOpen.visible = completed
	%Receiver.color = VfTheme.TEAL if completed else Color("#263d46")
	_submit_button.disabled = completed
	for field in _fields:
		field.editable = not completed
	_feedback.text = ("Jawaban diterima. " + accepted + ".") if completed else "Masukkan seluruh komponen untuk memverifikasi panel."
	_feedback.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.MUTED)
	_close_button.text = "Kembali ke menara" if completed else "Tutup (Esc)"
	if completed and not is_vault:
		var direction: Variant = _mirror_direction()
		if direction is Array and direction.size() == 2:
			_beam_vector = Vector2(direction[0], -float(direction[1]))
			_beam_progress = 0.0
			if animate and not VfTheme.session_reduced_motion:
				_beam_tween = create_tween()
				_beam_tween.tween_method(_set_beam_progress, 0.0, 1.0, laser_duration)
			else:
				_set_beam_progress(1.0)
	elif not completed:
		_set_beam_progress(0.0)


func _set_beam_progress(value: float) -> void:
	_beam_progress = value
	_update_beam()


func _update_beam() -> void:
	var beam := %Beam as Line2D
	beam.visible = completed and kind == "mirror" and _beam_progress > 0.0
	if not beam.visible:
		return
	var emitter := (%Emitter as Control).get_rect().get_center()
	var pivot := (%Mirror as Control).get_rect().get_center()
	# Scale the computed outgoing direction into the instrument diagram.
	var scale_unit := _mirror_stage.size.x * 0.35 / 3.0
	var endpoint := pivot + (_beam_vector * scale_unit * _beam_progress)
	beam.points = PackedVector2Array([emitter, pivot, endpoint])


func _apply_text_scale(node: Node, factor: float) -> void:
	if not is_equal_approx(factor, 1.0) and node is Control:
		if node is Label or node is LineEdit or node is Button:
			var font_size: int = node.get_theme_font_size("font_size")
			node.add_theme_font_size_override("font_size", roundi(font_size * factor))
	for child in node.get_children():
		_apply_text_scale(child, factor)


func _layout() -> void:
	var compact := _is_compact()
	_body.vertical = size.x < 600.0
	%Operation.visible = not compact
	%RoomName.add_theme_font_size_override("font_size", roundi((26.0 if compact else 32.0) * _font_factor))
	%SectionName.add_theme_font_size_override("font_size", roundi((13.0 if compact else 15.0) * _font_factor))
	$Margin/Page.add_theme_constant_override("separation", 8 if compact else 14)
	var margin := $Margin as MarginContainer
	for margin_name in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(margin_name, 12 if compact else (32 if margin_name.ends_with("left") or margin_name.ends_with("right") else 22))
	_vault_stage.custom_minimum_size = Vector2(220, 210) if compact else Vector2(280, 280)
	_mirror_stage.custom_minimum_size = _vault_stage.custom_minimum_size
	_vault_stage.size_flags_vertical = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	_mirror_stage.size_flags_vertical = _vault_stage.size_flags_vertical
	_close_button.custom_minimum_size.x = 95 if compact else 130
	_submit_button.custom_minimum_size.x = 125 if compact else 170


func _is_compact() -> bool:
	return size.x < 900.0 or size.y < 500.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
