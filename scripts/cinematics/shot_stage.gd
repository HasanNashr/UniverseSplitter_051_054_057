class_name ShotStage
extends Node2D
## Three-panel cinematic world for "Kristal di Timur", drawn from primitives
## (no binary art dependency). Panel i sits at x = i * 1280 inside the
## cinematic SubViewport, so the Camera2D can pan between them.
##
## `active_shot` and `crystal_light` are animated by the AnimationPlayer.
## Motion (clouds, head turn, wind, sparkles) is time-based and disabled when
## `motion_enabled` is false (reduced-motion preference).

const PANEL := Vector2(1280, 720)

@export var active_shot := 0:
	set(value):
		active_shot = value
		_apply_visibility()

@export var crystal_light := 1.0:
	set(value):
		crystal_light = value
		_apply_light()

@export var motion_enabled := true

var shots: Array[Node2D] = []
var crystal: AnimatedSprite2D
var crystal_glow: Sprite2D
var crystal_rays: Node2D

var _clouds: Node2D
var _head: Node2D
var _wind: Array[Node2D] = []
var _leaves: Array[Node2D] = []
var _sparkles: Array[Polygon2D] = []
var _time := 0.0
var _cloud_home: Array[Vector2] = []
var _modern_crystal: Sprite2D


func _ready() -> void:
	_build_panels()
	_apply_visibility()
	_apply_light()


func _process(delta: float) -> void:
	if not motion_enabled:
		return
	_time += delta
	if _clouds != null:
		for i in _clouds.get_child_count():
			var cloud := _clouds.get_child(i) as Node2D
			if cloud == null:
				continue
			var home: Vector2 = _cloud_home[i] if i < _cloud_home.size() else Vector2.ZERO
			cloud.position.x = home.x + fposmod(_time * (6.0 + i * 2.0), 140.0) - 70.0
			cloud.position.y = home.y + sin(_time * 0.4 + i) * 6.0
	if _head != null:
		_head.rotation = deg_to_rad(sin(_time * 0.7) * 2.5) + deg_to_rad(1.5)
	for i in _wind.size():
		var streak := _wind[i]
		streak.position.x = 200.0 + fposmod(_time * (90.0 + i * 30.0) + i * 180.0, 900.0)
		streak.modulate.a = 0.18 + 0.22 * sin(_time * 2.0 + i)
	for i in _leaves.size():
		var leaf := _leaves[i]
		leaf.position = Vector2(
			520.0 + i * 90.0 + sin(_time * 1.2 + i) * 22.0,
			420.0 + fposmod(_time * 26.0 + i * 60.0, 180.0)
		)
		leaf.rotation = _time * (0.8 + i * 0.2)
	if crystal_rays != null:
		crystal_rays.rotation = _time * 0.12
	for i in _sparkles.size():
		var twinkle := 0.25 + 0.75 * pow(maxf(0.0, sin(_time * 1.6 + i * 1.7)), 2.0)
		_sparkles[i].modulate.a = twinkle * clampf(crystal_light, 0.0, 1.0)
	_apply_light()


func _apply_visibility() -> void:
	for i in shots.size():
		shots[i].visible = i == active_shot


func _apply_light() -> void:
	var level := clampf(crystal_light, 0.0, 1.0)
	if _modern_crystal != null:
		_modern_crystal.modulate = Color(0.65 + 0.35 * level, 0.72 + 0.28 * level, 0.82 + 0.18 * level)
	if crystal_glow != null:
		var pulse := 0.9 if not motion_enabled else 0.85 + 0.15 * sin(_time * 1.4)
		crystal_glow.modulate.a = level * pulse
	if crystal_rays != null:
		crystal_rays.modulate.a = level * 0.7
	if crystal != null:
		crystal.modulate = Color(1, 1, 1, 0.55 + 0.45 * level)


# --- Construction -------------------------------------------------------

func _build_panels() -> void:
	shots.clear()
	for i in 3:
		var panel := Node2D.new()
		panel.name = ["VillageShot", "VektorShot", "CrystalShot"][i]
		panel.position = Vector2(PANEL.x * i, 0)
		add_child(panel)
		shots.append(panel)
	_build_village(shots[0])
	_build_vektor(shots[1])
	_build_crystal(shots[2])
	_upgrade_cinematic_art()


## Replace primitive presentation with original key art; the existing timeline,
## animation marks and story logic still drive the shot sequence.
func _upgrade_cinematic_art() -> void:
	const VALLEY := "res://assets/ui/title/valley-dawn.png"
	const MENTOR := "res://assets/cinematics/mentor-east.png"
	if not ResourceLoader.exists(VALLEY) or not ResourceLoader.exists(MENTOR):
		return
	var valley := load(VALLEY) as Texture2D
	var mentor := load(MENTOR) as Texture2D
	for panel in shots:
		for child in panel.get_children():
			if child is CanvasItem: child.hide()
		var sprite := Sprite2D.new()
		sprite.name = "OriginalKeyArt"
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var index := shots.find(panel)
		sprite.texture = mentor if index == 1 else valley
		if index == 2:
			# Close-up on the eastern observatory from the same establishing art.
			var close := AtlasTexture.new()
			close.atlas = valley
			close.region = Rect2(valley.get_width() * 0.44, 0, valley.get_width() * 0.56, valley.get_height() * 0.63)
			close.filter_clip = true
			sprite.texture = close
			_modern_crystal = sprite
		var factor := maxf(1540.0 / sprite.texture.get_width(), 720.0 / sprite.texture.get_height())
		sprite.scale = Vector2.ONE * factor
		panel.add_child(sprite)


func _build_village(panel: Node2D) -> void:
	# Wider than one panel: the opening pan moves the camera east, so the
	# village backdrop must extend past x=1280 (max view edge ~1425).
	_gradient(panel, Rect2(0, 0, PANEL.x + 260.0, PANEL.y), Color("#f6d7a8"), Color("#5f9fa8"))
	_circle(panel, Vector2(920, 190), 74, Color("#ffe9c4", 0.92))

	_clouds = Node2D.new()
	_clouds.name = "Clouds"
	panel.add_child(_clouds)
	_cloud_home.clear()
	for i in 3:
		var cloud := Node2D.new()
		cloud.position = Vector2(160 + i * 380, 110 + i * 55)
		_clouds.add_child(cloud)
		_cloud_home.append(cloud.position)
		_ellipse(cloud, Vector2(0, 0), Vector2(90, 26), Color("#fff3dd", 0.42))
		_ellipse(cloud, Vector2(54, 8), Vector2(64, 20), Color("#fff3dd", 0.32))
		_ellipse(cloud, Vector2(-52, 10), Vector2(52, 18), Color("#fff3dd", 0.28))

	_poly(panel, PackedVector2Array([
		Vector2(0, 430), Vector2(180, 330), Vector2(360, 410), Vector2(560, 300),
		Vector2(760, 400), Vector2(980, 320), Vector2(1180, 410), Vector2(1280, 380),
		Vector2(1420, 400), Vector2(1540, 360), Vector2(1540, 720), Vector2(0, 720),
	]), Color("#3c6b5a"))
	_poly(panel, PackedVector2Array([
		Vector2(0, 500), Vector2(220, 430), Vector2(430, 500), Vector2(660, 420),
		Vector2(900, 500), Vector2(1120, 440), Vector2(1280, 500),
		Vector2(1400, 460), Vector2(1540, 500), Vector2(1540, 720), Vector2(0, 720),
	]), Color("#2a5247"))
	_rect(panel, Rect2(0, 560, PANEL.x + 260.0, 160), Color("#1d3b32"))

	# Path into the village.
	_poly(panel, PackedVector2Array([
		Vector2(560, 720), Vector2(720, 720), Vector2(680, 560), Vector2(600, 560),
	]), Color("#c9a06a", 0.9))

	# Pond west of the road.
	_ellipse(panel, Vector2(300, 620), Vector2(170, 54), Color("#3f7f92"))
	_ellipse(panel, Vector2(300, 612), Vector2(140, 36), Color("#5aa3ad", 0.75))
	_ellipse(panel, Vector2(260, 604), Vector2(60, 12), Color("#9fd8d4", 0.6))

	for i in 3:
		_house(panel, Vector2(470 + i * 250, 470 + (i % 2) * 24), i)
	_house(panel, Vector2(1290, 486), 1)

	for i in 4:
		_tree(panel, Vector2(80 + i * 360, 520 - (i % 2) * 30), 0.9 + (i % 3) * 0.15)
	_tree(panel, Vector2(1420, 500), 1.05)

	# Distant crystal glint to the east.
	_diamond(panel, Vector2(1170, 330), 14, Color("#9fe8e0", 0.85))
	_ellipse(panel, Vector2(1170, 330), Vector2(34, 34), Color("#9fe8e0", 0.16))

	_letterbox_shade(panel)


func _build_vektor(panel: Node2D) -> void:
	_gradient(panel, Rect2(0, 0, PANEL.x, PANEL.y), Color("#f7d9a8"), Color("#b06a5f"))
	_ellipse(panel, Vector2(980, 170), Vector2(120, 120), Color("#ffe9c4", 0.8))
	_poly(panel, PackedVector2Array([
		Vector2(0, 470), Vector2(240, 400), Vector2(480, 470), Vector2(800, 390),
		Vector2(1060, 470), Vector2(1280, 420), Vector2(1280, 720), Vector2(0, 720),
	]), Color("#6b4a52"))
	_rect(panel, Rect2(0, 560, PANEL.x, 160), Color("#3c2b33"))

	# Wind streaks.
	_wind.clear()
	for i in 4:
		var streak := _line(panel, Vector2(0, 0), Vector2(120, 0), 5.0, Color("#ffe9c4", 0.3))
		streak.position = Vector2(200 + i * 220, 300 + i * 70)
		_wind.append(streak)

	# Leaves.
	_leaves.clear()
	for i in 4:
		var leaf := _diamond(panel, Vector2(520 + i * 90, 460), 8, Color("#d8a24a", 0.8))
		_leaves.append(leaf)

	var actor := Node2D.new()
	actor.name = "VektorActor"
	actor.position = Vector2(640, 470)
	panel.add_child(actor)

	_ellipse(actor, Vector2(0, 132), Vector2(78, 20), Color("#1d1418", 0.45))
	# Tunic and legs.
	_poly(actor, PackedVector2Array([
		Vector2(-42, 10), Vector2(42, 10), Vector2(56, 108), Vector2(-56, 108),
	]), Color("#2f7d74"))
	_poly(actor, PackedVector2Array([
		Vector2(-56, 108), Vector2(-20, 108), Vector2(-20, 138), Vector2(-46, 138),
	]), Color("#2a3b4a"))
	_poly(actor, PackedVector2Array([
		Vector2(56, 108), Vector2(20, 108), Vector2(20, 138), Vector2(46, 138),
	]), Color("#2a3b4a"))
	_poly(actor, PackedVector2Array([
		Vector2(-42, 10), Vector2(-78, 54), Vector2(-58, 66), Vector2(-24, 30),
	]), Color("#2f7d74"))
	_poly(actor, PackedVector2Array([
		Vector2(42, 10), Vector2(78, 54), Vector2(58, 66), Vector2(24, 30),
	]), Color("#2f7d74"))
	_rect(actor, Rect2(-10, 10, 20, 84), Color("#d8b478"))

	# Head group turns slowly.
	_head = Node2D.new()
	_head.name = "Head"
	_head.position = Vector2(0, -42)
	actor.add_child(_head)
	_circle(_head, Vector2(0, 0), 48, Color("#e8b98a"))
	_poly(_head, PackedVector2Array([
		Vector2(-48, -8), Vector2(-40, -44), Vector2(-6, -56), Vector2(30, -48),
		Vector2(48, -16), Vector2(44, -2), Vector2(30, -24), Vector2(-12, -26),
		Vector2(-40, -16),
	]), Color("#3a2a24"))
	_poly(_head, PackedVector2Array([
		Vector2(-50, -30), Vector2(46, -34), Vector2(48, -16), Vector2(-48, -12),
	]), Color("#d05050"))
	_poly(_head, PackedVector2Array([
		Vector2(44, -26), Vector2(96, -8), Vector2(88, 8), Vector2(40, -12),
	]), Color("#b03e3e"))
	_circle(_head, Vector2(-16, 4), 5, Color("#241f2b"))
	_circle(_head, Vector2(18, 4), 5, Color("#241f2b"))
	_rect(_head, Rect2(-6, 22, 16, 4), Color("#8a5648"))
	# Scarf tail.
	var scarf := _poly(_head, PackedVector2Array([
		Vector2(-34, 22), Vector2(-84, 40), Vector2(-74, 54), Vector2(-30, 38),
	]), Color("#37cdbc"))
	scarf.name = "ScarfTail"

	_letterbox_shade(panel)


func _build_crystal(panel: Node2D) -> void:
	_gradient(panel, Rect2(0, 0, PANEL.x, PANEL.y), Color("#241f3a"), Color("#8a4f5e"))
	for i in 26:
		var x := 40.0 + fposmod(i * 187.0, 1200.0)
		var y := 40.0 + fposmod(i * 97.0, 300.0)
		_circle(panel, Vector2(x, y), 1.6 + (i % 3) * 0.6, Color("#fff3d6", 0.35 + (i % 4) * 0.12))
	_poly(panel, PackedVector2Array([
		Vector2(0, 560), Vector2(260, 470), Vector2(560, 530), Vector2(820, 450),
		Vector2(1080, 520), Vector2(1280, 470), Vector2(1280, 720), Vector2(0, 720),
	]), Color("#1b1626"))
	_poly(panel, PackedVector2Array([
		Vector2(0, 640), Vector2(320, 590), Vector2(640, 620), Vector2(960, 580),
		Vector2(1280, 620), Vector2(1280, 720), Vector2(0, 720),
	]), Color("#120e1c"))

	# Pedestal.
	_poly(panel, PackedVector2Array([
		Vector2(540, 560), Vector2(740, 560), Vector2(780, 640), Vector2(500, 640),
	]), Color("#2b2338"))
	_poly(panel, PackedVector2Array([
		Vector2(560, 540), Vector2(720, 540), Vector2(740, 566), Vector2(540, 566),
	]), Color("#3a3050"))

	# Rays behind the crystal.
	crystal_rays = Node2D.new()
	crystal_rays.name = "Rays"
	crystal_rays.position = Vector2(640, 360)
	panel.add_child(crystal_rays)
	for i in 8:
		var angle := TAU * i / 8.0
		var dir := Vector2(cos(angle), sin(angle))
		var side := Vector2(-dir.y, dir.x) * 10.0
		_poly(crystal_rays, PackedVector2Array([
			dir * 30.0, dir * 250.0 + side, dir * 250.0 - side,
		]), Color("#bfe8e2", 0.18))

	# Soft radial glow.
	crystal_glow = Sprite2D.new()
	crystal_glow.name = "Glow"
	crystal_glow.texture = _radial_texture(192, Color("#d8fffa"), Color("#d8fffa00"))
	crystal_glow.position = Vector2(640, 360)
	crystal_glow.scale = Vector2(2.6, 2.6)
	panel.add_child(crystal_glow)

	crystal = AnimatedSprite2D.new()
	crystal.name = "CrystalSprite"
	crystal.sprite_frames = _crystal_frames()
	crystal.animation = "idle"
	crystal.position = Vector2(640, 360)
	crystal.scale = Vector2(4, 4)
	panel.add_child(crystal)
	crystal.play()

	_sparkles.clear()
	for i in 10:
		var at := Vector2(640 + cos(i * 2.1) * (150 + (i % 3) * 60), 360 + sin(i * 1.7) * (120 + (i % 4) * 40))
		_sparkles.append(_diamond(panel, at, 5 + (i % 3) * 2, Color("#d8fffa", 0.8)))

	# Foreground grass silhouette.
	for i in 18:
		var x := i * 74.0
		_poly(panel, PackedVector2Array([
			Vector2(x, 720), Vector2(x + 12, 660 + (i % 3) * 14), Vector2(x + 24, 720),
		]), Color("#0b0812", 0.9))

	_letterbox_shade(panel)


func _house(panel: Node2D, at: Vector2, variant: int) -> void:
	var body := Color("#6b4a3a") if variant != 1 else Color("#5b4a5a")
	_rect(panel, Rect2(at.x, at.y, 132, 96), body)
	_poly(panel, PackedVector2Array([
		Vector2(at.x - 16, at.y), Vector2(at.x + 66, at.y - 58), Vector2(at.x + 148, at.y),
	]), Color("#8a4a3a") if variant != 2 else Color("#4a6070"))
	_rect(panel, Rect2(at.x + 52, at.y + 44, 28, 52), Color("#3a2620"))
	_rect(panel, Rect2(at.x + 16, at.y + 28, 22, 22), Color("#ffd98a"))
	_rect(panel, Rect2(at.x + 94, at.y + 28, 22, 22), Color("#ffd98a"))


func _tree(panel: Node2D, at: Vector2, scale_factor: float) -> void:
	_rect(panel, Rect2(at.x - 6, at.y, 12, 64), Color("#3a2a24"))
	_circle(panel, at + Vector2(0, -24), 44 * scale_factor, Color("#2f6b4a"))
	_circle(panel, at + Vector2(-28, -8), 30 * scale_factor, Color("#357a54"))
	_circle(panel, at + Vector2(30, -4), 26 * scale_factor, Color("#285c40"))


func _letterbox_shade(panel: Node2D) -> void:
	_rect(panel, Rect2(0, 0, PANEL.x + 260.0, 76), Color("#050409", 0.85))
	_rect(panel, Rect2(0, PANEL.y - 76, PANEL.x + 260.0, 76), Color("#050409", 0.85))


# --- Primitives ---------------------------------------------------------

func _poly(parent: Node2D, points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	parent.add_child(poly)
	return poly


func _rect(parent: Node2D, rect: Rect2, color: Color) -> Polygon2D:
	return _poly(parent, PackedVector2Array([
		rect.position,
		rect.position + Vector2(rect.size.x, 0),
		rect.position + rect.size,
		rect.position + Vector2(0, rect.size.y),
	]), color)


func _circle(parent: Node2D, center: Vector2, radius: float, color: Color, segments := 28) -> Polygon2D:
	var points := PackedVector2Array()
	for i in segments:
		var angle := TAU * i / segments
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return _poly(parent, points, color)


func _ellipse(parent: Node2D, center: Vector2, radius: Vector2, color: Color, segments := 28) -> Polygon2D:
	var points := PackedVector2Array()
	for i in segments:
		var angle := TAU * i / segments
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return _poly(parent, points, color)


func _diamond(parent: Node2D, center: Vector2, size: float, color: Color) -> Polygon2D:
	return _poly(parent, PackedVector2Array([
		center + Vector2(0, -size), center + Vector2(size * 0.6, 0),
		center + Vector2(0, size), center + Vector2(-size * 0.6, 0),
	]), color)


func _line(parent: Node2D, from: Vector2, to: Vector2, width: float, color: Color) -> Polygon2D:
	var dir := (to - from).normalized()
	var side := Vector2(-dir.y, dir.x) * width * 0.5
	return _poly(parent, PackedVector2Array([
		from + side, to + side, to - side, from - side,
	]), color)


func _gradient(parent: Node2D, rect: Rect2, top: Color, bottom: Color) -> Sprite2D:
	var gradient := Gradient.new()
	gradient.set_color(0, top)
	gradient.set_color(1, bottom)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = int(rect.size.x)
	texture.height = int(rect.size.y)
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.position = rect.position
	parent.add_child(sprite)
	return sprite


func _radial_texture(size: int, center_color: Color, edge_color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, center_color)
	gradient.set_color(1, edge_color)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = size
	texture.height = size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _crystal_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 6.0)
	frames.set_animation_loop("idle", true)
	for i in 4:
		var path := "res://assets/ui/icons/crystal-idle-%d.png" % (i + 1)
		if ResourceLoader.exists(path):
			frames.add_frame("idle", load(path))
		else:
			frames.add_frame("idle", _procedural_crystal(i))
	return frames


func _procedural_crystal(frame: int) -> Texture2D:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var shimmer := 0.75 + frame * 0.06
	for y in 32:
		for x in 32:
			var dx := absf(x - 16.0) / (6.0 + absf(y - 16.0) * 0.28)
			var dy := absf(y - 16.0) / 14.0
			if dx + dy < 1.0:
				var edge := clampf(1.0 - (dx + dy), 0.0, 1.0)
				image.set_pixel(x, y, Color(0.55 + 0.3 * edge, 0.95 * shimmer, 0.92 * shimmer, 0.65 + 0.35 * edge))
	return ImageTexture.create_from_image(image)
