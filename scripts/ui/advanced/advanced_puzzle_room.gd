extends Control
## Authored room interface for the Sprint 04 basement and Sprint 05 tower
## panels. The problem data is editable in the scene Inspector. Only the
## validated transition is emitted to the world, which owns progression and
## saving.

signal closed
signal solved(kind: String)

const MatrixLab = preload("res://core/math_model/matrix_lab.gd")
const EPS := MatrixLab.EPS
const CLASSIFICATIONS := {"unique": "unik", "infinite": "tak hingga", "inconsistent": "tidak konsisten"}

@export_group("Brankas")
@export var vault_matrix: Array = [[0.0, 2.0, 0.0], [1.0, 3.0, 0.0], [0.0, 1.0, 1.0]]
@export_group("Ruang Cermin")
@export var mirror_matrix: Array = [[2.0, 1.0], [1.0, 2.0]]
@export var incident_vector: Array = [2.0, -1.0]
@export var control_matrix: Array = [[1.0, 3.0], [2.0, 1.0]]
@export var right_matrix: Array = [[0.0, 1.0], [1.0, 0.0]]
@export_group("Kalibrasi SPL")
@export var spl_systems: Array = [
	[[1.0, 1.0, 3.0], [1.0, -1.0, 1.0]],
	[[1.0, 1.0, 2.0], [2.0, 2.0, 4.0]],
	[[1.0, 1.0, 2.0], [1.0, 1.0, 5.0]],
]
@export var homogeneous_matrix: Array = [[1.0, 2.0], [2.0, 4.0]]
@export_group("Lift Matriks")
@export var cross_left: Array = [2.0, -1.0, 3.0]
@export var cross_right: Array = [1.0, 4.0, -2.0]
@export_group("Verifikasi Rank")
@export var rank_matrix: Array = [[2.0, 4.0, 1.0], [1.0, 2.0, 3.0], [3.0, 6.0, 4.0]]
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
@onready var _spl: Control = %SplForm
@onready var _lift: Control = %LiftForm
@onready var _rank: Control = %RankForm
@onready var _vault_stage: Control = %VaultStage
@onready var _mirror_stage: Control = %MirrorStage
@onready var _spl_stage: Control = %SplStage
@onready var _lift_stage: Control = %LiftStage
@onready var _rank_stage: Control = %RankStage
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
	_vault.visible = kind == "vault"
	_mirror.visible = kind == "mirror"
	_spl.visible = kind == "spl"
	_lift.visible = kind == "lift"
	_rank.visible = kind == "rank"
	_vault_stage.visible = kind == "vault"
	_mirror_stage.visible = kind == "mirror"
	_spl_stage.visible = kind == "spl"
	_lift_stage.visible = kind == "lift"
	_rank_stage.visible = kind == "rank"
	var text := _room_text()
	%RoomName.text = str(text["room"])
	%SectionName.text = str(text["section"])
	%ProblemTitle.text = str(text["problem"])
	%Operation.text = str(text["operation"])
	_set_prompt()
	_fields.clear()
	for field_name in _field_order():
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


func _field_order() -> Array:
	match kind:
		"vault": return ["Det", "I11", "I12", "I13", "I21", "I22", "I23", "I31", "I32", "I33"]
		"mirror": return ["VX", "VY", "T11", "T12", "T21", "T22"]
		"spl": return ["Cls1", "Cls2", "Cls3", "SolX", "SolY", "HomX", "HomY"]
		"lift": return ["CX", "CY", "CZ"]
		"rank": return ["Rank", "Nullity", "R11", "R12", "R13", "R21", "R22", "R23", "R31", "R32", "R33"]
	return []


func _room_text() -> Dictionary:
	match kind:
		"vault": return {"room": "B1   Brankas Determinan", "section": "LABORATORIUM MATRIKS", "problem": "Determinan dan invers", "operation": "A · A⁻¹ = I"}
		"mirror": return {"room": "L2   Ruang Cermin", "section": "PUNCAK MENARA", "problem": "Transformasi linear", "operation": "Av   /   AMB"}
		"spl": return {"room": "B2   Kalibrasi SPL", "section": "LABORATORIUM MATRIKS", "problem": "Sistem persamaan linear", "operation": "SPL · solusi · homogen"}
		"lift": return {"room": "B3   Lift Matriks", "section": "LABORATORIUM MATRIKS", "problem": "Hasil kali silang", "operation": "a × b"}
		"rank": return {"room": "B4   Verifikasi Rank", "section": "LABORATORIUM MATRIKS", "problem": "Rank, nulitas, transpose", "operation": "rank(A) · n(A) · Aᵀ"}
	return {}


func _set_prompt() -> void:
	match kind:
		"vault": %VaultPrompt.text = "A = " + _format_matrix(vault_matrix)
		"mirror": %MirrorPrompt.text = "A = %s     v = %s\nM = %s     B = %s" % [
			_format_matrix(mirror_matrix), str(incident_vector),
			_format_matrix(control_matrix), _format_matrix(right_matrix)]
		"spl": %SplPrompt.text = _spl_prompt()
		"lift": %LiftPrompt.text = "a = %s     b = %s" % [str(cross_left), str(cross_right)]
		"rank": %RankPrompt.text = "A = " + _format_matrix(rank_matrix)


func answer_fields() -> Array[LineEdit]:
	return _fields.duplicate()


func submit() -> bool:
	if not _configured or completed:
		return false
	var raw: Array[String] = []
	for field in _fields:
		var text := field.text.strip_edges()
		if text.is_empty():
			_show_error("Isi semua komponen. Gunakan titik desimal.")
			field.grab_focus()
			return false
		raw.append(text)
	var error := _verify(raw)
	if not error.is_empty():
		_show_error(error)
		return false
	completed = true
	_refresh_completion(true)
	_close_button.grab_focus()
	_scroll.scroll_vertical = 0
	solved.emit(kind)
	return true


func _verify(raw: Array[String]) -> String:
	var values: Variant = _numbers(raw)
	match kind:
		"vault": return _verify_vault(values)
		"mirror": return _verify_mirror(values)
		"spl": return _verify_spl(raw)
		"lift": return _verify_lift(values)
		"rank": return _verify_rank(values)
	return "Panel tidak dikenal."


func _numbers(raw: Array[String]) -> Variant:
	var out: Array = []
	for text in raw:
		if not text.is_valid_float() or not is_finite(text.to_float()):
			return null
		out.append(text.to_float())
	return out


func _verify_vault(values: Variant) -> String:
	if not values is Array or values.size() != 10:
		return "Isi semua komponen dengan bilangan valid. Gunakan titik desimal."
	var determinant: Variant = MatrixLab.det_obe(vault_matrix)
	var inverse: Variant = MatrixLab.inverse_gauss_jordan(vault_matrix)
	if determinant == null or inverse == null or not _near(values[0], determinant):
		return "Determinan atau invers belum tepat. Periksa kembali perhitungan."
	var supplied := [values.slice(1, 4), values.slice(4, 7), values.slice(7, 10)]
	var product: Variant = MatrixLab.multiply(vault_matrix, supplied)
	if not _matrix_near(supplied, inverse) or not _matrix_near(product, [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]):
		return "Determinan atau invers belum tepat. Periksa kembali perhitungan."
	return ""


func _verify_mirror(values: Variant) -> String:
	if not values is Array or values.size() != 6:
		return "Isi semua komponen dengan bilangan valid. Gunakan titik desimal."
	var direction: Variant = _mirror_direction()
	var transformed: Variant = MatrixLab.apply_matrix_operator(mirror_matrix, control_matrix, right_matrix)
	var supplied := [values.slice(2, 4), values.slice(4, 6)]
	if direction == null or not _matrix_near([values.slice(0, 2)], [direction]) or not _matrix_near(supplied, transformed):
		return "Arah atau hasil operator belum tepat. Periksa urutan perkalian matriks."
	return ""


func _verify_spl(raw: Array[String]) -> String:
	if raw.size() != 7:
		return "Isi semua komponen. Gunakan titik desimal."
	for i in 3:
		var expected := str(CLASSIFICATIONS.get(_status_key(MatrixLab.solve_spl_non_homogen(spl_systems[i])), ""))
		if _normalize_classification(raw[i]) != _normalize_classification(expected):
			return "Klasifikasi SPL %d belum tepat." % (i + 1)
	for i in range(3, raw.size()):
		if not raw[i].is_valid_float() or not is_finite(raw[i].to_float()):
			return "Isi solusi dan vektor dengan bilangan valid."
	var unique: Variant = MatrixLab.solve_spl_non_homogen(spl_systems[0])
	var solution: Array = unique.get("solution", []) if unique is Dictionary else []
	if solution.size() != 2 or not _near(raw[3].to_float(), solution[0]) or not _near(raw[4].to_float(), solution[1]):
		return "Solusi unik SPL pertama belum tepat."
	var x := raw[5].to_float()
	var y := raw[6].to_float()
	if absf(x) <= EPS and absf(y) <= EPS:
		return "Vektor homogen harus bukan vektor nol."
	var product: Variant = MatrixLab.multiply(homogeneous_matrix, [[x], [y]])
	if not _matrix_near(product, [[0.0], [0.0]]):
		return "A · v harus sama dengan vektor nol."
	return ""


func _verify_lift(values: Variant) -> String:
	if not values is Array or values.size() != 3:
		return "Isi semua komponen dengan bilangan valid. Gunakan titik desimal."
	var expected: Variant = MatrixLab.cross_product_3d(cross_left, cross_right)
	if not expected is Array:
		return "Data soal lift tidak valid."
	for i in 3:
		if not _near(values[i], expected[i]):
			return "Komponen hasil kali silang belum tepat."
	return ""


func _verify_rank(values: Variant) -> String:
	if not values is Array or values.size() != 11:
		return "Isi semua komponen dengan bilangan valid. Gunakan titik desimal."
	var stats: Variant = MatrixLab.rank_and_nullity(rank_matrix)
	var transposed: Variant = MatrixLab.transpose(rank_matrix)
	if not stats is Dictionary or not transposed is Array:
		return "Data soal rank tidak valid."
	if not _near(values[0], stats["rank"]) or not _near(values[1], stats["nullity"]):
		return "Rank atau nulitas belum tepat."
	var supplied := [values.slice(2, 5), values.slice(5, 8), values.slice(8, 11)]
	if not _matrix_near(supplied, transposed):
		return "Entri transpose belum tepat."
	return ""


func _restore_verified_fields() -> void:
	# A completed room may be viewed after a load. Its verified result can
	# be reconstructed from the authored problem without storing solutions.
	var values: Array = []
	match kind:
		"vault":
			var determinant: Variant = MatrixLab.det_obe(vault_matrix)
			var inverse: Variant = MatrixLab.inverse_gauss_jordan(vault_matrix)
			if determinant == null or not inverse is Array:
				return
			values.append(determinant)
			for row in inverse:
				values.append_array(row)
		"mirror":
			var direction: Variant = _mirror_direction()
			var transformed: Variant = MatrixLab.apply_matrix_operator(mirror_matrix, control_matrix, right_matrix)
			if not direction is Array or not transformed is Array:
				return
			values.append_array(direction)
			for row in transformed:
				values.append_array(row)
		"spl":
			for system in spl_systems:
				values.append(str(CLASSIFICATIONS.get(_status_key(MatrixLab.solve_spl_non_homogen(system)), "")))
			var unique: Variant = MatrixLab.solve_spl_non_homogen(spl_systems[0])
			var homogeneous: Variant = MatrixLab.solve_spl_homogen(homogeneous_matrix)
			if not unique is Dictionary or not homogeneous is Dictionary:
				return
			values.append_array(unique.get("solution", []))
			var basis: Array = homogeneous.get("basis", [])
			if basis.is_empty():
				return
			values.append_array(basis[0])
		"lift":
			var cross: Variant = MatrixLab.cross_product_3d(cross_left, cross_right)
			if not cross is Array:
				return
			values.append_array(cross)
		"rank":
			var stats: Variant = MatrixLab.rank_and_nullity(rank_matrix)
			var transposed: Variant = MatrixLab.transpose(rank_matrix)
			if not stats is Dictionary or not transposed is Array:
				return
			values.append_array([stats["rank"], stats["nullity"]])
			for row in transposed:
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


func _status_key(result: Variant) -> String:
	if not result is Dictionary:
		return ""
	return str(result.get("status", ""))


func _normalize_classification(text: String) -> String:
	var normalized := text.strip_edges().to_lower().replace("-", " ").replace("_", " ")
	while normalized.contains("  "):
		normalized = normalized.replace("  ", " ")
	match normalized:
		"unik", "unique", "satu", "solusi unik": return "unique"
		"tak hingga", "takhingga", "banyak", "infinite", "tak berhingga", "banyak solusi": return "infinite"
		"tidak", "tidak konsisten", "tidakkonsisten", "inconsistent", "tanpa solusi", "tidak ada solusi": return "inconsistent"
	return normalized


func _spl_prompt() -> String:
	var lines: PackedStringArray = []
	for i in spl_systems.size():
		var system: Array = spl_systems[i]
		var rows: PackedStringArray = []
		for row in system:
			rows.append("[%s | %s]" % [_join_numbers(row.slice(0, row.size() - 1)), str(row[row.size() - 1])])
		lines.append("%d) %s" % [i + 1, "   ".join(rows)])
	lines.append("Homogen: A = " + _format_matrix(homogeneous_matrix))
	return "\n".join(lines)


func _join_numbers(row: Array) -> String:
	var entries: PackedStringArray = []
	for value in row:
		entries.append(str(value))
	return ", ".join(entries)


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


func _status_texts() -> Dictionary:
	match kind:
		"vault": return {"pending": "Brankas terkunci", "accepted": "Brankas terbuka", "next_open": "Akses B2 terbuka", "next_locked": "Akses B2 terkunci"}
		"mirror": return {"pending": "Reseptor tidak aktif", "accepted": "Reseptor aktif", "next_open": "Akses L3 terbuka", "next_locked": "Akses L3 terkunci"}
		"spl": return {"pending": "Kalibrasi menunggu", "accepted": "Kalibrasi stabil", "next_open": "Akses B3 terbuka", "next_locked": "Akses B3 terkunci"}
		"lift": return {"pending": "Lift berhenti", "accepted": "Lift aktif", "next_open": "Akses B4 terbuka", "next_locked": "Akses B4 terkunci"}
		"rank": return {"pending": "Rank belum terverifikasi", "accepted": "Rank terverifikasi", "next_open": "Tangga keluar terbuka", "next_locked": "Tangga keluar terkunci"}
	return {}


func _refresh_completion(animate: bool) -> void:
	var text := _status_texts()
	var accepted := str(text.get("accepted", "Panel terverifikasi"))
	%InstrumentStatus.text = accepted if completed else str(text.get("pending", "Panel menunggu"))
	%InstrumentStatus.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.GOLD)
	%NextRoom.text = str(text.get("next_open", "")) if completed else str(text.get("next_locked", ""))
	%NextRoom.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.MUTED)
	%VaultClosed.visible = not completed
	%VaultOpen.visible = completed
	%SplMachineOff.visible = not completed
	%SplMachineOn.visible = completed
	%LiftClosed.visible = not completed
	%LiftOpen.visible = completed
	%LadderLocked.visible = not completed
	%LadderOpen.visible = completed
	%Receiver.color = VfTheme.TEAL if completed else Color("#263d46")
	_submit_button.disabled = completed
	for field in _fields:
		field.editable = not completed
	_feedback.text = ("Jawaban diterima. " + accepted + ".") if completed else "Masukkan seluruh komponen untuk memverifikasi panel."
	_feedback.add_theme_color_override("font_color", VfTheme.TEAL if completed else VfTheme.MUTED)
	_close_button.text = "Kembali ke menara" if completed else "Tutup (Esc)"
	if completed and kind == "mirror":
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
	var stage_size := Vector2(220, 210) if compact else Vector2(280, 280)
	for stage in [_vault_stage, _mirror_stage, _spl_stage, _lift_stage, _rank_stage]:
		stage.custom_minimum_size = stage_size
		stage.size_flags_vertical = Control.SIZE_FILL if compact else Control.SIZE_EXPAND_FILL
	_close_button.custom_minimum_size.x = 95 if compact else 130
	_submit_button.custom_minimum_size.x = 125 if compact else 170


func _is_compact() -> bool:
	return size.x < 1024.0 or size.y < 600.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	closed.emit()
