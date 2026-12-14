extends RefCounted
## Deterministic pixel-art textures shared by both renderers of the Phase 3
## renderer A/B proof. Generated at runtime so the PoC needs no external art.
##
## Port ke Rust (gdext): VvAbArt melukis tiap tekstur ke buffer RGBA8 dan
## mengembalikannya sebagai PackedByteArray; cache tekstur serta pembuatan
## Image/ImageTexture tetap di sini. Bila ekstensi tidak dimuat, fungsi jatuh
## ke implementasi GDScript asli (_gd).

const TILE := 16
const TILE_COUNT := 12
const WATER_FRAMES := 4
const ATLAS_COLS := TILE_COUNT + WATER_FRAMES  # 16 columns of 16px

const GRASS := Color("#2e6b3c")
const GRASS_LIGHT := Color("#3a7d48")
const GRASS_DARK := Color("#245530")
const TREE := Color("#1d3a26")
const TREE_DARK := Color("#12251a")
const TREE_LIGHT := Color("#2c5233")
const WATER := Color("#1e4d78")
const WATER_MID := Color("#2f6da3")
const WATER_LIGHT := Color("#6fb3d9")
const ROAD := Color("#8a6a46")
const ROAD_LIGHT := Color("#9c7c54")
const ROAD_DARK := Color("#6f5436")
const IVORY := Color("#f1e9d8")
const TEAL := Color("#37cdbc")
const GOLD := Color("#d8b478")
const NAVY := Color("#081725")
const MUTED := Color("#9cb6b8")

static var _cache: Dictionary = {}


static func _texture_from_pixels(w: int, h: int, data: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data))


static func _cache_texture(key: String, tex: ImageTexture) -> ImageTexture:
	_cache[key] = tex
	return tex


# --- Public textures -----------------------------------------------------

static func tile_atlas() -> ImageTexture:
	if _cache.has("atlas"):
		return _cache["atlas"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("atlas", _texture_from_pixels(TILE * ATLAS_COLS, TILE, ClassDB.class_call_static("VvAbArt", "atlas_pixels")))
	return _gd_tile_atlas()


static func _gd_tile_atlas() -> ImageTexture:
	var img := Image.create(TILE * ATLAS_COLS, TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for id in range(TILE_COUNT):
		_paint_tile(img, id, id)
	for frame in range(WATER_FRAMES):
		_paint_water(img, TILE_COUNT + frame, frame)
	var tex := ImageTexture.create_from_image(img)
	_cache["atlas"] = tex
	return tex


static func player_texture() -> ImageTexture:
	return _character("player", NAVY, TEAL, GOLD, IVORY)


static func npc_texture(variant: int) -> ImageTexture:
	var looks := [
		[Color("#d8894a"), Color("#7a4a2a"), IVORY, IVORY],   # anak
		[Color("#b8b0a0"), Color("#5a4a6a"), GOLD, IVORY],     # kakek / pedagang
		[Color("#2a3a5a"), Color("#4a5a7a"), MUTED, IVORY],    # penjaga
		[Color("#3a6a4a"), Color("#2f6b5a"), TEAL, IVORY],     # penyembuh
		[Color("#8a4a3a"), Color("#a05a34"), GOLD, IVORY],     # penginapan
	]
	var look: Array = looks[variant % looks.size()]
	return _character("npc%d" % variant, look[0], look[1], look[2], look[3])


static func enemy_texture() -> ImageTexture:
	if _cache.has("enemy"):
		return _cache["enemy"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("enemy", _texture_from_pixels(16, 16, ClassDB.class_call_static("VvAbArt", "enemy_pixels")))
	return _gd_enemy_texture()


static func _gd_enemy_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body := Color("#7a4fa0")
	var dark := Color("#4a2a68")
	var light := Color("#a97ac9")
	_ellipse(img, 8, 10, 6, 5, dark)
	_ellipse(img, 8, 9, 6, 5, body)
	_ellipse(img, 6, 7, 3, 2, light)
	_rect(img, 5, 8, 2, 2, IVORY)
	_rect(img, 9, 8, 2, 2, IVORY)
	_rect(img, 5, 8, 1, 1, NAVY)
	_rect(img, 9, 8, 1, 1, NAVY)
	_rect(img, 6, 12, 4, 1, dark)
	var tex := ImageTexture.create_from_image(img)
	_cache["enemy"] = tex
	return tex


static func trainer_texture() -> ImageTexture:
	if _cache.has("trainer"):
		return _cache["trainer"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("trainer", _texture_from_pixels(16, 16, ClassDB.class_call_static("VvAbArt", "trainer_pixels")))
	return _gd_trainer_texture()


static func _gd_trainer_texture() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_rect(img, 5, 2, 6, 5, Color("#b04848"))
	_rect(img, 6, 3, 4, 3, IVORY)
	_rect(img, 4, 7, 8, 6, Color("#8a2a2a"))
	_rect(img, 3, 8, 2, 4, Color("#b04848"))
	_rect(img, 11, 8, 2, 4, Color("#b04848"))
	_rect(img, 5, 13, 2, 2, NAVY)
	_rect(img, 9, 13, 2, 2, NAVY)
	_rect(img, 7, 1, 2, 2, GOLD)
	var tex := ImageTexture.create_from_image(img)
	_cache["trainer"] = tex
	return tex


static func crystal_texture() -> ImageTexture:
	if _cache.has("crystal"):
		return _cache["crystal"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("crystal", _texture_from_pixels(16, 24, ClassDB.class_call_static("VvAbArt", "crystal_pixels")))
	return _gd_crystal_texture()


static func _gd_crystal_texture() -> ImageTexture:
	var img := Image.create(16, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var core := Color("#59f0e2")
	var edge := Color("#1f8f9a")
	var shine := Color("#d8fffb")
	for y in range(2, 22):
		var half := int(round(float(y - 2) * 0.35)) + 1
		if y > 16:
			half = max(1, 6 - int(round(float(y - 16) * 0.8)))
		_rect(img, 8 - half, y, half * 2, 1, edge)
		_rect(img, 8 - half + 1, y, max(1, half * 2 - 2), 1, core)
	_rect(img, 6, 6, 2, 8, shine)
	_rect(img, 9, 9, 1, 5, shine)
	var tex := ImageTexture.create_from_image(img)
	_cache["crystal"] = tex
	return tex


static func canopy_texture() -> ImageTexture:
	if _cache.has("canopy"):
		return _cache["canopy"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("canopy", _texture_from_pixels(48, 32, ClassDB.class_call_static("VvAbArt", "canopy_pixels")))
	return _gd_canopy_texture()


static func _gd_canopy_texture() -> ImageTexture:
	var img := Image.create(48, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_ellipse(img, 24, 18, 21, 11, Color("#16301f"))
	_ellipse(img, 14, 14, 12, 9, Color("#1d3a26"))
	_ellipse(img, 33, 15, 12, 9, Color("#1d3a26"))
	_ellipse(img, 24, 10, 13, 8, Color("#244a2e"))
	_ellipse(img, 20, 9, 6, 4, Color("#31633c"))
	_ellipse(img, 31, 12, 5, 3, Color("#2c5233"))
	var tex := ImageTexture.create_from_image(img)
	_cache["canopy"] = tex
	return tex


static func house_texture() -> ImageTexture:
	if _cache.has("house"):
		return _cache["house"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("house", _texture_from_pixels(48, 40, ClassDB.class_call_static("VvAbArt", "house_pixels")))
	return _gd_house_texture()


static func _gd_house_texture() -> ImageTexture:
	var img := Image.create(48, 40, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_rect(img, 4, 14, 40, 24, Color("#c9b48a"))
	_rect(img, 4, 30, 40, 8, Color("#a8906a"))
	for row in range(0, 14):
		var x0 := 24 - (row + 1) * 2
		var w := (row + 1) * 4
		_rect(img, x0, 2 + row, w, 1, Color("#8a3a34") if row < 12 else Color("#6a2a26"))
	_rect(img, 18, 22, 12, 16, Color("#5a3a22"))
	_rect(img, 21, 25, 6, 13, Color("#3a2414"))
	_rect(img, 8, 20, 7, 6, Color("#7ab8d0"))
	_rect(img, 33, 20, 7, 6, Color("#7ab8d0"))
	_rect(img, 22, 6, 4, 4, GOLD)
	var tex := ImageTexture.create_from_image(img)
	_cache["house"] = tex
	return tex


static func portal_texture() -> ImageTexture:
	if _cache.has("portal"):
		return _cache["portal"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("portal", _texture_from_pixels(32, 48, ClassDB.class_call_static("VvAbArt", "portal_pixels")))
	return _gd_portal_texture()


static func _gd_portal_texture() -> ImageTexture:
	var img := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(6, 46):
		var t := float(y - 6) / 40.0
		var a := 0.25 + 0.55 * t
		_rect(img, 6, y, 20, 1, Color(TEAL.r, TEAL.g, TEAL.b, a * 0.5))
	for i in range(6):
		var inset := 6 + i * 2
		_rect(img, inset, 4 + i * 2, 32 - inset * 2, 44 - i * 2, Color(GOLD.r, GOLD.g, GOLD.b, 0.10))
	_rect(img, 7, 8, 3, 38, GOLD)
	_rect(img, 22, 8, 3, 38, GOLD)
	_rect(img, 7, 6, 18, 3, GOLD)
	_rect(img, 10, 12, 12, 3, Color(1, 1, 1, 0.6))
	var tex := ImageTexture.create_from_image(img)
	_cache["portal"] = tex
	return tex


static func gate_texture() -> ImageTexture:
	if _cache.has("gate"):
		return _cache["gate"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("gate", _texture_from_pixels(16, 32, ClassDB.class_call_static("VvAbArt", "gate_pixels")))
	return _gd_gate_texture()


static func _gd_gate_texture() -> ImageTexture:
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wood := Color("#6a4a2a")
	var wood_light := Color("#8a6a3a")
	var iron := Color("#3a3a44")
	_rect(img, 1, 0, 3, 32, wood)
	_rect(img, 12, 0, 3, 32, wood)
	_rect(img, 1, 4, 14, 3, wood_light)
	_rect(img, 1, 15, 14, 3, wood_light)
	_rect(img, 1, 26, 14, 3, wood_light)
	_rect(img, 0, 0, 16, 2, iron)
	_rect(img, 5, 7, 1, 24, wood.darkened(0.2))
	_rect(img, 10, 7, 1, 24, wood.darkened(0.2))
	_cache["gate"] = ImageTexture.create_from_image(img)
	return _cache["gate"]


static func shadow_texture() -> ImageTexture:
	if _cache.has("shadow"):
		return _cache["shadow"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("shadow", _texture_from_pixels(16, 6, ClassDB.class_call_static("VvAbArt", "shadow_pixels")))
	return _gd_shadow_texture()


static func _gd_shadow_texture() -> ImageTexture:
	var img := Image.create(16, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_ellipse(img, 8, 3, 7, 2, Color(0, 0, 0, 0.38))
	var tex := ImageTexture.create_from_image(img)
	_cache["shadow"] = tex
	return tex


static func light_gradient() -> ImageTexture:
	if _cache.has("light"):
		return _cache["light"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("light", _texture_from_pixels(128, 128, ClassDB.class_call_static("VvAbArt", "light_pixels")))
	return _gd_light_gradient()


static func _gd_light_gradient() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var d := Vector2(x - 64, y - 64).length() / 64.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	var tex := ImageTexture.create_from_image(img)
	_cache["light"] = tex
	return tex


static func water_texture() -> ImageTexture:
	if _cache.has("watertex"):
		return _cache["watertex"]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture("watertex", _texture_from_pixels(32, 32, ClassDB.class_call_static("VvAbArt", "water_pixels")))
	return _gd_water_texture()


static func _gd_water_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(WATER)
	for y in range(32):
		for x in range(32):
			var v := sin(float(x) * 0.5 + float(y) * 0.9) * 0.5 + 0.5
			var c := WATER.lerp(WATER_MID, v * 0.6)
			if int((x + y * 2) % 11) == 0 and v > 0.7:
				c = WATER_LIGHT
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache["watertex"] = tex
	return tex


# --- Painting helpers ----------------------------------------------------

static func _paint_tile(img: Image, col: int, id: int) -> void:
	var x0 := col * TILE
	match id:
		0:  # grass
			_rect(img, x0, 0, TILE, TILE, GRASS)
			_dots(img, x0, 0, TILE, TILE, GRASS_LIGHT, 5, 1)
			_dots(img, x0, 0, TILE, TILE, GRASS_DARK, 7, 3)
		1:  # tree wall
			_rect(img, x0, 0, TILE, TILE, TREE)
			_ellipse(img, x0 + 5, 6, 5, 4, TREE_DARK)
			_ellipse(img, x0 + 11, 10, 5, 4, TREE_DARK)
			_ellipse(img, x0 + 8, 3, 3, 2, TREE_LIGHT)
			_dots(img, x0, 0, TILE, TILE, TREE_LIGHT, 6, 2)
		2:  # ice floor
			_rect(img, x0, 0, TILE, TILE, Color("#a8d8e8"))
			for i in range(0, 16, 4):
				_rect(img, x0 + i, 0, 1, TILE, Color("#cfeef7"))
		3:  # wind zone
			_rect(img, x0, 0, TILE, TILE, Color("#b8d8c4"))
			for y in range(2, 16, 4):
				_rect(img, x0 + 2, y, 12, 1, Color("#e0f0e4"))
		4:  # tall grass
			_rect(img, x0, 0, TILE, TILE, Color("#3f7a46"))
			for i in range(1, 16, 3):
				_rect(img, x0 + i, 4, 1, 12, Color("#2c5a34"))
				_rect(img, x0 + i + 1, 6, 1, 8, Color("#4f8f56"))
		5:  # dirt road
			_rect(img, x0, 0, TILE, TILE, ROAD)
			_dots(img, x0, 0, TILE, TILE, ROAD_LIGHT, 4, 1)
			_dots(img, x0, 0, TILE, TILE, ROAD_DARK, 6, 4)
		6:  # water base (animated frames are separate columns)
			_rect(img, x0, 0, TILE, TILE, WATER)
			_rect(img, x0 + 2, 4, 12, 1, WATER_MID)
			_rect(img, x0 + 1, 10, 10, 1, WATER_MID)
		7:  # flower grass
			_rect(img, x0, 0, TILE, TILE, GRASS)
			_dots(img, x0, 0, TILE, TILE, GRASS_LIGHT, 6, 2)
			_rect(img, x0 + 3, 4, 2, 2, Color("#e06fa8"))
			_rect(img, x0 + 10, 7, 2, 2, Color("#f2d05a"))
			_rect(img, x0 + 6, 12, 2, 2, Color("#e06fa8"))
		8:  # ruins floor
			_rect(img, x0, 0, TILE, TILE, Color("#6a6474"))
			for i in range(0, 16, 8):
				_rect(img, x0 + i, 0, 1, TILE, Color("#514c5a"))
				_rect(img, x0, i, TILE, 1, Color("#514c5a"))
		9:  # stall facade
			_rect(img, x0, 0, TILE, TILE, Color("#a05a34"))
			for y in range(0, 16, 4):
				_rect(img, x0, y, TILE, 2, Color("#7a3a20"))
			_rect(img, x0 + 2, 2, 12, 3, GOLD)
		10:  # dock
			_rect(img, x0, 0, TILE, TILE, Color("#7a5a3a"))
			for y in range(0, 16, 4):
				_rect(img, x0, y, TILE, 1, Color("#5a3e24"))
		11:  # sand
			_rect(img, x0, 0, TILE, TILE, Color("#c9b985"))
			_dots(img, x0, 0, TILE, TILE, Color("#dccf9f"), 4, 2)
			_dots(img, x0, 0, TILE, TILE, Color("#a89860"), 7, 1)


static func _paint_water(img: Image, col: int, frame: int) -> void:
	var x0 := col * TILE
	_rect(img, x0, 0, TILE, TILE, WATER)
	var phase := frame * 4
	for y in range(2, 16, 5):
		var yy := (y + phase) % TILE
		_rect(img, x0 + 2, yy, 10, 1, WATER_MID)
		_rect(img, x0 + 8, (yy + 2) % TILE, 6, 1, WATER_MID)
	_rect(img, x0 + 4 + (frame % 2) * 4, (3 + phase) % TILE, 3, 1, WATER_LIGHT)


static func _character(key: String, hair: Color, cloth: Color, accent: Color, skin: Color) -> ImageTexture:
	if _cache.has(key):
		return _cache[key]
	if ClassDB.class_exists("VvAbArt"):
		return _cache_texture(key, _texture_from_pixels(16, 16, ClassDB.class_call_static("VvAbArt", "character_pixels", hair, cloth, accent, skin)))
	return _gd_character(key, hair, cloth, accent, skin)


static func _gd_character(key: String, hair: Color, cloth: Color, accent: Color, skin: Color) -> ImageTexture:
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# legs / boots
	_rect(img, 5, 13, 2, 3, NAVY)
	_rect(img, 9, 13, 2, 3, NAVY)
	# body
	_rect(img, 4, 7, 8, 6, cloth)
	_rect(img, 4, 7, 8, 1, cloth.lightened(0.18))
	_rect(img, 6, 9, 4, 4, cloth.darkened(0.18))
	# arms
	_rect(img, 3, 8, 2, 4, cloth)
	_rect(img, 11, 8, 2, 4, cloth)
	_rect(img, 3, 11, 2, 1, skin)
	_rect(img, 11, 11, 2, 1, skin)
	# belt
	_rect(img, 5, 12, 6, 1, accent)
	# head
	_rect(img, 5, 2, 6, 5, skin)
	_rect(img, 5, 2, 6, 2, hair)
	_rect(img, 4, 3, 1, 3, hair)
	_rect(img, 11, 3, 1, 3, hair)
	# eyes
	_rect(img, 6, 4, 1, 1, NAVY)
	_rect(img, 9, 4, 1, 1, NAVY)
	# outline feet
	_rect(img, 5, 15, 6, 1, Color(0, 0, 0, 0.25))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
				img.set_pixel(xx, yy, c)


static func _dots(img: Image, x0: int, y0: int, w: int, h: int, c: Color, step: int, phase: int) -> void:
	for yy in range(y0, y0 + h):
		for xx in range(x0, x0 + w):
			if (xx + yy * 3 + phase) % step == 0:
				img.set_pixel(xx, yy, c)


static func _ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, c: Color) -> void:
	for yy in range(cy - ry, cy + ry + 1):
		for xx in range(cx - rx, cx + rx + 1):
			var dx := float(xx - cx) / float(max(1, rx))
			var dy := float(yy - cy) / float(max(1, ry))
			if dx * dx + dy * dy <= 1.0:
				if xx >= 0 and yy >= 0 and xx < img.get_width() and yy < img.get_height():
					img.set_pixel(xx, yy, c)
