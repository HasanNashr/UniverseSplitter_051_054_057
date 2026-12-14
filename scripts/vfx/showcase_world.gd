class_name ShowcaseWorld
extends Node2D
## Procedural HD-2D field vignette used by VfxShowcase.
##
## Draws a layered village/forest scene inside an arbitrary rect and exposes
## anchor points (pond, crystal, actor, house door) so the VFX nodes can be
## positioned without hard-coded coordinates. Presentation only.
##
## Port ke Rust (gdext): VvShowcaseWorld menghitung anchor dari rect + waktu
## bila ekstensi dimuat; semua draw call tetap di sini. Jika tidak, metode
## jatuh ke implementasi GDScript asli (_gd_).

const SKY_TOP := Color("#06121d")
const SKY_MID := Color("#0f2c38")
const SKY_LOW := Color("#43503f")
const HILL_FAR := Color("#0e2731")
const HILL_MID := Color("#12363a")
const HILL_NEAR := Color("#173f35")
const GROUND := Color("#1c4636")
const GROUND_DARK := Color("#153a2d")
const GROUND_LIGHT := Color("#2a5a42")
const PATH := Color("#a8895c")
const PATH_LIGHT := Color("#b29264")
const POND_BASE := Color("#0d2a33")
const POND_EDGE := Color("#2b6b6a")
const CRYSTAL := Color("#5fe0cc")
const TREE_TRUNK := Color("#4a3524")
const TREE_LEAF := Color("#1d4a33")
const TREE_LEAF_LIGHT := Color("#2d6a45")
const HOUSE_BODY := Color("#3a2c22")
const HOUSE_ROOF := Color("#5a3d2c")
const HOUSE_WINDOW := Color("#f0c46a")

var rect := Rect2(0, 0, 480, 300)
var time := 0.0
var actor_pos := Vector2.ZERO
var pond_rect := Rect2()
var crystal_pos := Vector2.ZERO
var house_door := Vector2.ZERO


func setup(p_rect: Rect2) -> void:
	rect = p_rect
	position = rect.position
	_recompute()


func _process(delta: float) -> void:
	time += delta
	_recompute()
	queue_redraw()


func _recompute() -> void:
	var state := _layout_state()
	pond_rect = state["pond_rect"]
	crystal_pos = state["crystal_pos"]
	house_door = state["house_door"]
	actor_pos = state["actor_pos"]


func _layout_state() -> Dictionary:
	if ClassDB.class_exists("VvShowcaseWorld"):
		return ClassDB.class_call_static("VvShowcaseWorld", "layout", rect, time)
	return _gd_layout_state()


func _draw() -> void:
	var w := rect.size
	if w.x < 8.0 or w.y < 8.0:
		return
	var horizon := w.y * 0.56
	_draw_sky(w, horizon)
	_draw_hills(w, horizon)
	_draw_ground(w, horizon)
	_draw_pond()
	_draw_path(w, horizon)
	_draw_house(w)
	_draw_trees(w, horizon)
	_draw_crystal(w)
	_draw_foreground(w)
	_draw_frame(w)


func _draw_sky(w: Vector2, horizon: float) -> void:
	var bands := 18
	for i in bands:
		var t := float(i) / float(bands - 1)
		var c: Color
		if t < 0.55:
			c = SKY_TOP.lerp(SKY_MID, t / 0.55)
		else:
			c = SKY_MID.lerp(SKY_LOW, (t - 0.55) / 0.45)
		draw_rect(Rect2(0, horizon * t, w.x, horizon / float(bands) + 1.0), c)
	for i in 26:
		var sx := fmod(float(i * 97 + 13), w.x)
		var sy := fmod(float(i * 53 + 7), horizon * 0.68)
		draw_rect(Rect2(sx, sy, 1.5, 1.5), Color(0.9, 0.95, 0.9, 0.35))
	var moon := Vector2(w.x * 0.80, horizon * 0.24)
	var r := minf(w.x, w.y) * 0.035
	for i in 10:
		var t := float(i) / 9.0
		draw_circle(moon, r * (1.0 + (1.0 - t) * 2.2),
			Color(0.95, 0.85, 0.6, 0.012 + 0.008 * t))
	draw_circle(moon, r, Color(0.96, 0.89, 0.68, 0.85))


func _draw_hills(w: Vector2, horizon: float) -> void:
	_ridge(w, horizon - w.y * 0.06, w.y * 0.028, HILL_FAR, 0.4)
	_ridge(w, horizon - w.y * 0.02, w.y * 0.022, HILL_MID, 2.1)
	_ridge(w, horizon + 1.0, w.y * 0.016, HILL_NEAR, 4.3)


func _ridge(w: Vector2, y_base: float, amp: float, color: Color, phase: float) -> void:
	var pts := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var t := float(i) / float(steps)
		var y := y_base + sin(t * 4.2 + phase) * amp + sin(t * 9.5 + phase * 1.7) * amp * 0.3
		pts.append(Vector2(t * w.x, y))
	pts.append(Vector2(w.x, w.y))
	pts.append(Vector2(0, w.y))
	draw_colored_polygon(pts, color)


func _draw_ground(w: Vector2, horizon: float) -> void:
	draw_rect(Rect2(0, horizon, w.x, w.y - horizon), GROUND)
	draw_rect(Rect2(0, horizon, w.x, 2.0), Color(0.35, 0.55, 0.38, 0.5))
	for i in 48:
		var gx := fmod(float(i * 71 + 31), w.x)
		var gy := horizon + fmod(float(i * 37 + 11), maxf(w.y - horizon - 2.0, 1.0))
		var c := GROUND_LIGHT if i % 3 == 0 else GROUND_DARK
		draw_rect(Rect2(gx, gy, 2.0, 1.0), Color(c.r, c.g, c.b, 0.5))


func _draw_pond() -> void:
	var center := pond_rect.get_center()
	var radii := pond_rect.size * 0.5
	_ellipse(center + Vector2(0, 2), radii + Vector2(5, 4), Color("#1b2a22"), 32)
	_ellipse(center, radii, POND_BASE, 32)
	_ellipse(center - Vector2(0, 1), radii * Vector2(0.92, 0.82), Color(0.10, 0.30, 0.34, 0.8), 32)
	for i in 10:
		var a := PI + TAU * float(i) / 20.0
		var p := center + Vector2(cos(a) * radii.x, sin(a) * radii.y)
		draw_rect(Rect2(p, Vector2(2, 1)), Color(0.45, 0.75, 0.70, 0.5))
	for i in 4:
		var t := float(i) / 3.0
		var p := center + Vector2(radii.x * (0.15 + t * 0.55),
			radii.y * (0.10 + fmod(t * 3.1, 0.6)))
		draw_rect(Rect2(p, Vector2(4.0, 1.0)), Color(0.55, 0.85, 0.80, 0.35))
	for i in 5:
		var x := pond_rect.position.x + pond_rect.size.x * (0.12 + 0.18 * float(i))
		var y := pond_rect.position.y + pond_rect.size.y * (0.05 if i % 2 == 0 else 0.9)
		draw_line(Vector2(x, y), Vector2(x + sin(time + i) * 1.5, y - 5.0 - float(i % 3)),
			Color(0.25, 0.45, 0.28, 0.8), 1.2)


func _draw_path(w: Vector2, horizon: float) -> void:
	var start := Vector2(w.x * 0.50, w.y)
	var mid := Vector2(w.x * 0.62, (start.y + house_door.y) * 0.5)
	var pts := PackedVector2Array([start, mid, house_door])
	draw_polyline(pts, PATH, 14.0)
	draw_polyline(pts, PATH_LIGHT, 7.0)
	for i in 7:
		var t := float(i) / 6.0
		var p := start.lerp(mid, t).lerp(mid.lerp(house_door, t), t)
		draw_rect(Rect2(p + Vector2(-2, 0), Vector2(4, 2)), Color(0.55, 0.45, 0.30, 0.6))


func _draw_house(w: Vector2) -> void:
	var bw := w.x * 0.14
	var bh := w.y * 0.16
	var body := Rect2(house_door.x - bw * 0.5, house_door.y - bh, bw, bh)
	draw_rect(body, HOUSE_BODY)
	var roof := PackedVector2Array([
		body.position + Vector2(-bw * 0.1, 1),
		body.position + Vector2(bw * 0.5, -bh * 0.55),
		Vector2(body.end.x + bw * 0.1, body.position.y),
	])
	draw_colored_polygon(roof, HOUSE_ROOF)
	draw_rect(Rect2(house_door.x - 4.0, house_door.y - bh * 0.45, 8.0, bh * 0.45),
		Color("#2a1d15"))
	var window := Rect2(body.position.x + bw * 0.18, body.position.y + bh * 0.22,
		bw * 0.22, bh * 0.24)
	draw_circle(window.get_center(), bw * 0.22, Color(0.95, 0.78, 0.40, 0.10))
	draw_rect(window, HOUSE_WINDOW)


func _draw_trees(w: Vector2, horizon: float) -> void:
	var spots := [
		Vector2(w.x * 0.04, horizon + w.y * 0.06),
		Vector2(w.x * 0.22, horizon - w.y * 0.02),
		Vector2(w.x * 0.90, horizon + w.y * 0.10),
		Vector2(w.x * 0.64, horizon + w.y * 0.03),
	]
	for i in spots.size():
		var scale_factor := clampf(w.x * 0.05, 10.0, 34.0) * (0.75 + 0.15 * float(i % 2))
		_tree(spots[i], scale_factor, i % 2 == 0)


func _tree(at: Vector2, s: float, back: bool) -> void:
	_ellipse(at + Vector2(0, 1), Vector2(s * 0.25, s * 0.08), Color(0, 0, 0, 0.22), 12)
	var trunk := Color(TREE_TRUNK.r, TREE_TRUNK.g, TREE_TRUNK.b, 0.9 if back else 1.0)
	draw_rect(Rect2(at.x - s * 0.08, at.y - s * 0.35, s * 0.16, s * 0.35), trunk)
	var leaf := TREE_LEAF if back else TREE_LEAF_LIGHT
	var sway := sin(time * 0.8 + at.x) * s * 0.03
	draw_circle(at + Vector2(0, -s * 0.55), s * 0.38, leaf)
	draw_circle(at + Vector2(-s * 0.22 + sway, -s * 0.42), s * 0.28, leaf)
	draw_circle(at + Vector2(s * 0.22 + sway, -s * 0.44), s * 0.30, leaf)
	draw_circle(at + Vector2(0, -s * 0.70), s * 0.24,
		Color(leaf.r + 0.06, leaf.g + 0.10, leaf.b + 0.04, 1.0))


func _draw_crystal(w: Vector2) -> void:
	var bob := sin(time * 1.5) * 2.0
	var base := crystal_pos + Vector2(0, bob)
	var s := clampf(w.x * 0.035, 7.0, 18.0)
	_ellipse(base + Vector2(0, s * 0.95), Vector2(s * 1.5, s * 0.38),
		Color(0.35, 0.85, 0.80, 0.10), 16)
	draw_rect(Rect2(base.x - s * 0.6, base.y + s * 0.9, s * 1.2, s * 0.35),
		Color("#243b44"))
	var outer := PackedVector2Array([
		base + Vector2(0, -s), base + Vector2(s * 0.55, 0),
		base + Vector2(0, s * 0.9), base + Vector2(-s * 0.55, 0),
	])
	draw_colored_polygon(outer, CRYSTAL)
	var inner := PackedVector2Array([
		base + Vector2(0, -s * 0.55), base + Vector2(s * 0.28, 0),
		base + Vector2(0, s * 0.5), base + Vector2(-s * 0.28, 0),
	])
	draw_colored_polygon(inner, Color(0.85, 0.98, 0.95, 0.85))


func _draw_foreground(w: Vector2) -> void:
	for i in 30:
		var gx := fmod(float(i * 47 + 9), w.x)
		var gh := 4.0 + fmod(float(i * 13), 7.0)
		draw_line(Vector2(gx, w.y - 2.0),
			Vector2(gx + sin(time + i) * 2.0, w.y - 2.0 - gh),
			Color(0.10, 0.22, 0.16, 0.8), 1.5)


func _draw_frame(w: Vector2) -> void:
	draw_rect(Rect2(0, 0, w.x, w.y), Color(0.85, 0.70, 0.45, 0.18), false, 1.0)
	var tick := 8.0
	var gold := Color(0.85, 0.70, 0.45, 0.55)
	draw_line(Vector2(4, 4), Vector2(4 + tick, 4), gold, 1.0)
	draw_line(Vector2(4, 4), Vector2(4, 4 + tick), gold, 1.0)
	draw_line(Vector2(w.x - 4 - tick, 4), Vector2(w.x - 4, 4), gold, 1.0)
	draw_line(Vector2(w.x - 4, 4), Vector2(w.x - 4, 4 + tick), gold, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(10, w.y - 9), "HD-2D FIELD VIGNETTE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.70, 0.45, 0.55))
	draw_rect(Rect2(6, w.y - 22, 168, 17), Color(0, 0, 0, 0.55))
	draw_string(ThemeDB.fallback_font, Vector2(10, w.y - 9), "HD-2D FIELD VIGNETTE",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.88, 0.72, 1.0))


func _ellipse(center: Vector2, radii: Vector2, color: Color, segments := 32) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(pts, color)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_layout_state() -> Dictionary:
	var w := rect.size
	var horizon := w.y * 0.56
	var pond := Rect2(Vector2(w.x * 0.08, horizon + w.y * 0.10),
		Vector2(w.x * 0.28, w.y * 0.17))
	var crystal := Vector2(w.x * 0.42, horizon + w.y * 0.14)
	var door := Vector2(w.x * 0.78, horizon + w.y * 0.24)
	var walk := 0.5 + 0.5 * sin(time * 0.35)
	var actor := Vector2(lerpf(w.x * 0.40, w.x * 0.66, walk),
		horizon + w.y * 0.28 + sin(time * 2.2) * 2.0)
	return {"pond_rect": pond, "crystal_pos": crystal, "house_door": door, "actor_pos": actor}
