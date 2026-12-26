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
@export_group("Altar Ortonormal")
## Three crystals whose Gram-Schmidt basis is the L1 answer.
@export var altar_crystals: Array = [[3.0, 4.0, 0.0], [7.0, 1.0, 0.0], [10.0, 1.0, 5.0]]
## Samples and scalars used by is_subspace_under_samples for every zone.
@export var altar_samples: Array = [[1.0, 2.0, 0.0], [0.0, 1.0, 0.0], [1.0, 1.0, 0.0], [0.0, 2.0, 1.0]]
@export var altar_scalars: Array = [-2.0, 0.5]
## One entry per zone: {"label": String, "rule": {"kind": "linear"|"integer", ...}}.
@export var altar_zones: Array = [
	{"label": "Zona A", "rule": {"kind": "linear", "coefficients": [0.0, 0.0, 1.0], "rhs": 0.0}},
	{"label": "Zona B", "rule": {"kind": "linear", "coefficients": [1.0, 1.0, 1.0], "rhs": 2.0}},
	{"label": "Zona C", "rule": {"kind": "integer"}},
]
@export_group("Guardian Eigen")
## Shield matrix of the L3 boss; its spectrum drives the panel answer.
@export var guardian_matrix: Array = [[4.0, 1.0], [2.0, 3.0]]
## Boss hit points; each valid answer lands this many strikes.
@export var guardian_hp := 3
## Delay between the three strikes after a valid answer (seconds).
@export var strike_duration := 0.4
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
var _guardian_hp_left := 3
var _guardian_striking := false

@onready var _vault: Control = %VaultForm
@onready var _mirror: Control = %MirrorForm
@onready var _spl: Control = %SplForm
@onready var _lift: Control = %LiftForm
@onready var _rank: Control = %RankForm
@onready var _altar: Control = %AltarForm
@onready var _guardian: Control = %GuardianForm
@onready var _vault_stage: Control = %VaultStage
@onready var _mirror_stage: Control = %MirrorStage
@onready var _spl_stage: Control = %SplStage
@onready var _lift_stage: Control = %LiftStage
@onready var _rank_stage: Control = %RankStage
@onready var _altar_stage: Control = %AltarStage
@onready var _guardian_stage: Control = %GuardianStage
@onready var _feedback: Label = %Feedback
@onready var _submit_button: Button = %Submit
@onready var _close_button: Button = %Dismiss
@onready var _body: BoxContainer = %Body
@onready var _scroll: ScrollContainer = %BodyScroll


func _ready() -> void:
	_submit_button.pressed.connect(submit)
	_close_button.pressed.connect(_close)
	%GuardianAttack.pressed.connect(_on_guardian_attack)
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
	_altar.visible = kind == "altar"
	_guardian.visible = kind == "guardian"
	_vault_stage.visible = kind == "vault"
	_mirror_stage.visible = kind == "mirror"
	_spl_stage.visible = kind == "spl"
	_lift_stage.visible = kind == "lift"
	_rank_stage.visible = kind == "rank"
	_altar_stage.visible = kind == "altar"
	_guardian_stage.visible = kind == "guardian"
	_guardian_hp_left = 0 if completed else guardian_hp
	_update_guardian()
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
		"altar": return ["ZoneA", "ZoneB", "ZoneC", "E1X", "E1Y", "E1Z", "E2X", "E2Y", "E2Z", "E3X", "E3Y", "E3Z"]
		"guardian": return ["Lambda1", "Lambda2", "V1X", "V1Y", "V2X", "V2Y"]
	return []


func _room_text() -> Dictionary:
	match kind:
		"vault": return {"room": "B1   Brankas Determinan", "section": "LABORATORIUM MATRIKS", "problem": "Determinan dan invers", "operation": "A · A⁻¹ = I"}
		"mirror": return {"room": "L2   Ruang Cermin", "section": "PUNCAK MENARA", "problem": "Transformasi linear", "operation": "Av   /   AMB"}
		"spl": return {"room": "B2   Kalibrasi SPL", "section": "LABORATORIUM MATRIKS", "problem": "Sistem persamaan linear", "operation": "SPL · solusi · homogen"}
		"lift": return {"room": "B3   Lift Matriks", "section": "LABORATORIUM MATRIKS", "problem": "Hasil kali silang", "operation": "a × b"}
		"rank": return {"room": "B4   Verifikasi Rank", "section": "LABORATORIUM MATRIKS", "problem": "Rank, nulitas, transpose", "operation": "rank(A) · n(A) · Aᵀ"}
		"altar": return {"room": "L1   Altar Ortonormal", "section": "PUNCAK MENARA", "problem": "Subruang dan Gram-Schmidt", "operation": "S ⊂ R³   /   GS(v₁,v₂,v₃)"}
		"guardian": return {"room": "L3   Guardian Eigen", "section": "PUNCAK MENARA", "problem": "Nilai eigen dan vektor eigen", "operation": "det(A − λI) = 0"}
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
		"altar": %AltarPrompt.text = _altar_prompt()
		"guardian": %GuardianPrompt.text = "Perisai Guardian: A = %s\nHitung nilai eigen dari det(A − λI) = 0, lalu satu vektor eigen bukan nol untuk masing-masing.\nNilai eigen ditulis menaik. Vektor eigen boleh dikalikan skalar selama normanya > 0.000001." % _format_matrix(guardian_matrix)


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
	# L1 mixes text answers (ya/tidak) with numeric basis components, so it is
	# validated from the raw strings before number parsing.
	if kind == "altar":
		return _verify_altar(raw)
	var values: Variant = _numbers(raw)
	match kind:
		"vault": return _verify_vault(values)
		"mirror": return _verify_mirror(values)
		"spl": return _verify_spl(raw)
		"lift": return _verify_lift(values)
		"rank": return _verify_rank(values)
		"guardian": return _verify_guardian(values)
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


func _verify_altar(raw: Array[String]) -> String:
	if raw.size() != 12 or altar_zones.size() < 3:
		return "Isi tiga zona dan sembilan komponen basis."
	for i in mini(altar_zones.size(), 3):
		var rule: Dictionary = altar_zones[i].get("rule", {})
		var expected := MatrixLab.is_subspace_under_samples(rule, altar_samples, altar_scalars)
		if not _zone_matches(raw[i], expected):
			return "%s: jawab ya atau tidak dengan tepat." % str(altar_zones[i].get("label", "Zona"))
	var basis: Array = []
	for i in range(3, 12):
		var text := raw[i]
		if not text.is_valid_float() or not is_finite(text.to_float()):
			return "Isi komponen basis dengan bilangan valid. Gunakan titik desimal."
		basis.append(text.to_float())
	var submitted := [basis.slice(0, 3), basis.slice(3, 6), basis.slice(6, 9)]
	if not _is_gs_answer(submitted, altar_crystals):
		return "Basis belum ortonormal atau tidak sejajar kristal. Periksa Gram-Schmidt."
	return ""


func _verify_guardian(values: Variant) -> String:
	if not values is Array or values.size() != 6:
		return "Isi semua komponen dengan bilangan valid. Gunakan titik desimal."
	var eigenvalues: Variant = MatrixLab.eigenvalues_2x2(guardian_matrix)
	if not eigenvalues is Array or eigenvalues.size() != 2:
		return "Data perisai Guardian tidak valid."
	if not _near(values[0], eigenvalues[0]) or not _near(values[1], eigenvalues[1]):
		return "Nilai eigen harus tepat dan ditulis menaik (λ1 ≤ λ2)."
	if not MatrixLab.verify_eigenvector(guardian_matrix, values[0], [values[2], values[3]], EPS):
		return "Vektor eigen pertama belum tepat atau masih vektor nol."
	if not MatrixLab.verify_eigenvector(guardian_matrix, values[1], [values[4], values[5]], EPS):
		return "Vektor eigen kedua belum tepat atau masih vektor nol."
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
		"altar":
			for i in mini(altar_zones.size(), 3):
				var expected := MatrixLab.is_subspace_under_samples(
					altar_zones[i].get("rule", {}), altar_samples, altar_scalars)
				values.append("ya" if expected else "tidak")
			var basis: Variant = MatrixLab.gram_schmidt_3d(altar_crystals[0], altar_crystals[1], altar_crystals[2])
			if not basis is Array:
				return
			for vector in basis:
				values.append_array(vector)
		"guardian":
			var eigenvalues: Variant = MatrixLab.eigenvalues_2x2(guardian_matrix)
			if not eigenvalues is Array or eigenvalues.size() != 2:
				return
			values.append_array(eigenvalues)
			for eigenvalue in eigenvalues:
				var eigenvector: Variant = MatrixLab.eigenspace_basis_2x2(guardian_matrix, eigenvalue)
				if not eigenvector is Array or eigenvector.size() != 2:
					return
				values.append_array(eigenvector)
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


func _altar_prompt() -> String:
	var lines: PackedStringArray = []
	for i in mini(altar_zones.size(), 3):
		lines.append("%s: aturan %s" % [str(altar_zones[i].get("label", "Zona")), _rule_text(altar_zones[i].get("rule", {}))])
	lines.append("Sampel: %s" % str(altar_samples))
	lines.append("Skalar uji: %s" % str(altar_scalars))
	if altar_crystals.size() == 3:
		lines.append("Kristal: v1 = %s, v2 = %s, v3 = %s" % [
			str(altar_crystals[0]), str(altar_crystals[1]), str(altar_crystals[2])])
	return "\n".join(lines)


func _rule_text(rule: Dictionary) -> String:
	if str(rule.get("kind", "")) == "integer":
		return "semua komponen bilangan bulat"
	var coefficients: Array = rule.get("coefficients", [])
	var axes := ["x", "y", "z"]
	var text := ""
	for i in mini(coefficients.size(), 3):
		var value := float(coefficients[i])
		if is_zero_approx(value):
			continue
		var magnitude := absf(value)
		var body := "%s%s" % ["" if is_equal_approx(magnitude, 1.0) else ("%g" % magnitude), axes[i]]
		if text.is_empty():
			text = ("-" if value < 0.0 else "") + body
		else:
			text += (" - " if value < 0.0 else " + ") + body
	return (text if not text.is_empty() else "0") + " = " + str(rule.get("rhs", 0))


func _zone_matches(text: String, expected: bool) -> bool:
	var answer: bool
	match text.strip_edges().to_lower():
		"ya", "iya": answer = true
		"tidak": answer = false
		_: return false
	return answer == expected


## Port of starter5 `is_gs_answer`: an orthonormal basis is unique only up to
## signs, so the answer is judged by properties instead of exact numbers.
func _is_gs_answer(basis: Array, v: Array) -> bool:
	if basis.size() != 3 or v.size() != 3:
		return false
	for vector in basis + v:
		if not vector is Array or vector.size() != 3:
			return false
	for i in 3:
		if not _tiny(_dot3(basis[i], basis[i]) - 1.0):
			return false
		for j in range(i + 1, 3):
			if not _tiny(_dot3(basis[i], basis[j])):
				return false
	if not _all_tiny(_cross3(v[0], basis[0])):
		return false
	var normal := _cross3(v[0], v[1])
	if not _all_tiny(_cross3(_cross3(basis[0], basis[1]), normal)):
		return false
	return absf(_dot3(normal, v[2])) > 1e-5 and _all_tiny(_cross3(normal, basis[2]))


func _dot3(a: Array, b: Array) -> float:
	return float(a[0]) * float(b[0]) + float(a[1]) * float(b[1]) + float(a[2]) * float(b[2])


func _cross3(a: Array, b: Array) -> Array:
	return [
		float(a[1]) * float(b[2]) - float(a[2]) * float(b[1]),
		float(a[2]) * float(b[0]) - float(a[0]) * float(b[2]),
		float(a[0]) * float(b[1]) - float(a[1]) * float(b[0]),
	]


func _tiny(value: float) -> bool:
	return absf(value) <= 1e-5


func _all_tiny(values: Array) -> bool:
	for value in values:
		if not _tiny(float(value)):
			return false
	return true


## L3 boss state: three shield pips, one per strike. An ordinary attack is
## reflected by the shield; only eigenvector directions get through.
func _update_guardian() -> void:
	if not is_node_ready():
		return
	%GuardianHp1.visible = _guardian_hp_left >= 1
	%GuardianHp2.visible = _guardian_hp_left >= 2
	%GuardianHp3.visible = _guardian_hp_left >= 3
	%GuardianBody.visible = _guardian_hp_left > 0
	%GuardianDown.visible = _guardian_hp_left <= 0


func _on_guardian_attack() -> void:
	if kind != "guardian" or completed or _guardian_hp_left <= 0:
		return
	_show_error("Perisai memantulkan serangan biasa. Gunakan arah vektor eigen.")
	%GuardianReflect.visible = true
	%GuardianReflect.modulate.a = 1.0
	if not VfTheme.session_reduced_motion:
		var tween := create_tween()
		tween.tween_property(%GuardianReflect, "modulate:a", 0.0, 0.9)
	else:
		%GuardianReflect.visible = false


## Three sequential strikes after a valid answer, one shield pip each. A tween
## chain (bound to this node) is used instead of an awaited coroutine so a room
## closed mid-sequence is cleaned up by the engine without resuming on freed
## nodes. Reduced motion skips this and drops the pips instantly.
func _play_guardian_strikes() -> void:
	if _guardian_striking or guardian_hp <= 0:
		return
	_guardian_striking = true
	var strike := %GuardianStrike as Control
	var tween := create_tween()
	for hit in guardian_hp:
		tween.tween_callback(func() -> void:
			strike.visible = true
			strike.position = _guardian_strike_point(hit, false))
		tween.tween_property(strike, "position", _guardian_strike_point(hit, true), strike_duration * 0.8)
		tween.tween_interval(strike_duration * 0.2)
		tween.tween_callback(func() -> void:
			strike.visible = false
			_guardian_hp_left = maxi(0, _guardian_hp_left - 1)
			_update_guardian())
	tween.tween_callback(func() -> void: _guardian_striking = false)


func _guardian_strike_point(hit: int, impact: bool) -> Vector2:
	var stage := _guardian_stage.size
	var from := Vector2(stage.x * (0.16 + 0.05 * hit), stage.y * (0.8 - 0.04 * hit))
	var to := Vector2(stage.x * (0.52 + 0.02 * hit), stage.y * (0.44 - 0.03 * hit))
	return to if impact else from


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
		"altar": return {"pending": "Kristal belum selaras", "accepted": "Altar ortonormal aktif", "next_open": "Akses L2 terbuka", "next_locked": "Akses L2 terkunci"}
		"guardian": return {"pending": "Perisai Guardian aktif", "accepted": "Guardian Eigen dikalahkan", "next_open": "Puncak menara tuntas", "next_locked": "Perisai Guardian aktif"}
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
	if kind == "altar":
		%AltarLeaning.visible = not completed
		%AltarAligned.visible = completed
		if completed and animate and not VfTheme.session_reduced_motion:
			for axis in [%AxisX, %AxisY, %AxisZ]:
				(axis as Control).scale = Vector2(0.2, 0.2)
				var grow := create_tween()
				grow.tween_property(axis, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK)
	if kind == "guardian":
		if completed:
			if animate and not VfTheme.session_reduced_motion and _guardian_hp_left > 0:
				_play_guardian_strikes()
			else:
				_guardian_hp_left = 0
		else:
			_guardian_hp_left = guardian_hp
		_update_guardian()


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
	for stage in [_vault_stage, _mirror_stage, _spl_stage, _lift_stage, _rank_stage, _altar_stage, _guardian_stage]:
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
