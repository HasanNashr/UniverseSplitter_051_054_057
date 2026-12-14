class_name CombatPolish
extends Node2D
## Battle feedback overlays: hit flash, damage popup, weakness burst, break shatter.
##
## Presentation only. Add as a child of the battle scene (above the arena) and
## call hit_at() / weakness_at() / break_at() from existing battle signals.
## All effects are pooled and capped, and reduced motion removes the burst
## rotation while keeping the readable colour + number.
##
## Port ke Rust (gdext): VvCombatPolish memegang hitungan murni (warna elemen,
## label popup, kurva alpha, radius ring, pulse, ray break, parameter flash);
## node, pool dan draw call tetap di sini. Bila ekstensi tidak dimuat, metode
## jatuh ke implementasi GDScript asli (_gd_).

const FLASH_SHADER := preload("res://assets/shaders/hd2d_combat_flash.gdshader")

const ELEMENT_COLORS := {
	"fire": Color(0.95, 0.42, 0.28),
	"ice": Color(0.48, 0.78, 0.95),
	"thunder": Color(0.95, 0.82, 0.36),
	"wind": Color(0.52, 0.86, 0.55),
	"earth": Color(0.80, 0.62, 0.38),
	"light": Color(0.95, 0.90, 0.68),
	"dark": Color(0.62, 0.48, 0.86),
}

@export var reduced_motion := false
@export var max_effects := 24

var _fx: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []


func hit_at(pos: Vector2, amount := 0, color := Color(0.95, 0.91, 0.85)) -> void:
	_spawn("hit", pos, {"amount": amount, "color": color, "life": 0.9})
	_spawn_flash(pos, Color(color.r, color.g, color.b, 0.8), 10.0, 0.45)


func weakness_at(pos: Vector2, element := "fire") -> void:
	var color: Color = ELEMENT_COLORS.get(element, Color.WHITE)
	_spawn("weakness", pos, {"element": element, "color": color, "life": 1.2})
	_spawn_flash(pos, Color(color.r, color.g, color.b, 0.9), 8.0, 0.6)


func break_at(pos: Vector2) -> void:
	_spawn("break", pos, {"color": Color(0.85, 0.78, 0.55), "life": 1.1})
	_spawn_flash(pos, Color(0.95, 0.86, 0.55, 0.95), 14.0, 0.7)


func element_color(element: String) -> Color:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "element_color", element)
	return _gd_element_color(element)


func _spawn(kind: String, pos: Vector2, data: Dictionary) -> void:
	if _fx.size() >= max_effects:
		_fx.pop_front()
	data["kind"] = kind
	data["pos"] = pos
	data["age"] = 0.0
	data["max_life"] = float(data["life"])
	_fx.append(data)


func _spawn_flash(pos: Vector2, color: Color, rays: float, life: float) -> void:
	if _flashes.size() >= max_effects:
		return
	var quad := ColorRect.new()
	quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quad.z_index = -1
	quad.size = Vector2(64, 64)
	quad.position = pos - quad.size * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = FLASH_SHADER
	var params := _flash_params(color, rays)
	for key in params:
		mat.set_shader_parameter(String(key), params[key])
	quad.material = mat
	add_child(quad)
	_flashes.append({"node": quad, "material": mat, "age": 0.0, "life": life})


func _process(delta: float) -> void:
	for fx in _fx:
		fx["age"] = float(fx["age"]) + delta
	_fx = _fx.filter(func(entry: Dictionary) -> bool:
		return float(entry["age"]) < float(entry["max_life"]))
	for flash in _flashes:
		flash["age"] = float(flash["age"]) + delta
		var progress := _progress_at(float(flash["age"]), float(flash["life"]))
		(flash["material"] as ShaderMaterial).set_shader_parameter("progress", progress)
	var expired := _flashes.filter(func(entry: Dictionary) -> bool:
		return float(entry["age"]) >= float(entry["life"]))
	_flashes = _flashes.filter(func(entry: Dictionary) -> bool:
		return float(entry["age"]) < float(entry["life"]))
	for entry in expired:
		var node: ColorRect = entry["node"]
		if is_instance_valid(node):
			node.queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for fx in _fx:
		var p := _progress_at(float(fx["age"]), float(fx["max_life"]))
		var pos: Vector2 = fx["pos"]
		# Hold full opacity for the first half so the demo card always reads.
		var alpha := _alpha_at(float(fx["age"]), float(fx["max_life"]))
		match String(fx["kind"]):
			"hit":
				var color: Color = fx["color"]
				draw_arc(pos, _hit_radius(p), 0.0, TAU, 24,
					Color(color.r, color.g, color.b, alpha * 0.7), 1.5)
				var diamond := PackedVector2Array([
					pos + Vector2(0, -3), pos + Vector2(3, 0),
					pos + Vector2(0, 3), pos + Vector2(-3, 0),
				])
				draw_colored_polygon(diamond, Color(color.r, color.g, color.b, alpha * 0.8))
				var label := _hit_label(int(fx["amount"]))
				var at := pos + Vector2(-8, -24.0 - p * 20.0)
				draw_string(font, at + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(0, 0, 0, alpha * 0.7))
				draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
					Color(color.r, color.g, color.b, alpha))
			"weakness":
				var color: Color = fx["color"]
				var icon := _element_icon(String(fx["element"]))
				var pulse := _pulse(p)
				draw_arc(pos, _weakness_radius(p), 0.0, TAU, 28,
					Color(color.r, color.g, color.b, alpha * 0.8), 2.0)
				if icon != null:
					var side := 16.0 * pulse
					draw_texture_rect(icon, Rect2(pos - Vector2(side, side) * 0.5,
						Vector2(side, side)), false, Color(1, 1, 1, alpha))
				draw_string(font, pos + Vector2(-18, -20.0), "WEAK",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
					Color(color.r, color.g, color.b, alpha))
			"break":
				var color: Color = fx["color"]
				for i in 6:
					var ray := _break_ray(i, p)
					draw_line(pos + ray[0], pos + ray[1],
						Color(color.r, color.g, color.b, alpha), 2.0)
				draw_string(font, pos + Vector2(-20, -18.0 - p * 8.0), "BREAK",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
					Color(color.r, color.g, color.b, alpha))


func _element_icon(element: String) -> Texture2D:
	var path := "res://assets/env/icons/element-%s.svg" % element
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func effect_count() -> int:
	return _fx.size() + _flashes.size()


func clear() -> void:
	_fx.clear()
	for entry in _flashes:
		var node: ColorRect = entry["node"]
		if is_instance_valid(node):
			node.queue_free()
	_flashes.clear()
	queue_redraw()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_element_color(element: String) -> Color:
	return ELEMENT_COLORS.get(element, Color.WHITE)


func _flash_params(color: Color, rays: float) -> Dictionary:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "flash_params", color, rays, reduced_motion)
	return {"flash_color": color, "rays": rays, "reduced_motion": reduced_motion, "progress": 0.0}


func _progress_at(age: float, life: float) -> float:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "progress_at", age, life)
	return clampf(age / life, 0.0, 1.0)


func _alpha_at(age: float, max_life: float) -> float:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "alpha_at", age, max_life)
	var p := clampf(age / max_life, 0.0, 1.0)
	return minf((1.0 - p) * 2.0, 1.0)


func _hit_label(amount: int) -> String:
	if ClassDB.class_exists("VvCombatPolish"):
		return str(ClassDB.class_call_static("VvCombatPolish", "hit_label", amount))
	if amount > 0:
		return "-%d" % amount
	return "hit"


func _hit_radius(p: float) -> float:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "hit_radius", p)
	return 6.0 + p * 20.0


func _weakness_radius(p: float) -> float:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "weakness_radius", p)
	return 10.0 + p * 18.0


func _pulse(p: float) -> float:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "pulse", p)
	return 1.0 + sin(p * PI) * 0.45


func _break_ray(index: int, p: float) -> PackedVector2Array:
	if ClassDB.class_exists("VvCombatPolish"):
		return ClassDB.class_call_static("VvCombatPolish", "break_ray", index, p)
	var angle := float(index) * TAU / 6.0 + 0.35
	var dir := Vector2.from_angle(angle)
	var length := 5.0 + p * 22.0
	return PackedVector2Array([dir * 4.0, dir * length])
