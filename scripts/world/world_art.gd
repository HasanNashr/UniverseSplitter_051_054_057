extends RefCounted
## Deterministic pixel art for the layered 2D world proof.
##
## Everything is generated at runtime from integer math, so there are no binary
## assets to track and the output is identical on every platform and run.
## Tiles are 16x16 (legacy tile size); actors are 16x16 with feet at the bottom.
##
## Port ke Rust (gdext): matematika murni (hash, shade, baris facing, frame air,
## indeks sheet, key frame, region atlas) dihitung VvWorldArt bila ekstensi
## dimuat; painter Image/ImageTexture dan cache sheet tetap di sini. Tanpa
## ekstensi, fungsi jatuh ke implementasi GDScript asli (_gd).

const TILE := 16
const ATLAS_COLS := 12

const GRASS := Color("#2c5a35")
const TREE := Color("#16281c")
const ICE := Color("#a8d8e8")
const WIND := Color("#5d7a4a")
const TALL_GRASS := Color("#2f6b3a")
const ROAD := Color("#7a5c3b")
const WATER := Color("#2a5a8a")
const FLOWER := Color("#2f6b3a")
const RUINS := Color("#666670")
const STALL := Color("#7a4a3a")
const DOCK := Color("#6a4f33")
const SAND := Color("#c2a86a")

const SKIN := Color("#f0c8a0")
const HAIR := Color("#2a1c14")
const IVORY := Color("#f1e9d8")
const TEAL := Color("#37cdbc")
const GOLD := Color("#d8b478")

# Authored Aseprite sheets. They are additive: when a sheet is missing the
# procedural painters below still produce the old art, so stripped builds and
# tests keep working. Layouts mirror the Aseprite tags in each sheet's JSON.
const ACTOR_DIR := "res://assets/world/actors/"
const HERO_SHEET := ACTOR_DIR + "hero_pixel.png"
const NPC_SHEET := ACTOR_DIR + "npc_pixel.png"
const ENEMY_SHEET := ACTOR_DIR + "enemy_pixel.png"
const TRAINER_SHEET := ACTOR_DIR + "trainer_pixel.png"
const CHEST_SHEET := ACTOR_DIR + "chest_pixel.png"
const PORTAL_SHEET := ACTOR_DIR + "portal_pixel.png"
const PROPS_SHEET := "res://assets/world/props/forest_props.png"
const SHEET_FRAME := 32
const HERO_COLS := 3
const NPC_COLS := 12
const ENEMY_COLS := 3
const TRAINER_COLS := 3
const CHEST_COLS := 2
const PORTAL_COLS := 3
const PROPS_COLS := 4
const PROP_COUNT := 12
## Water animation frames live after the 12 base columns of terrain-v2.png.
const WATER_FRAMES := 3
const TERRAIN_V2_COLS := 12 + WATER_FRAMES
## 8 shade variants per map for the 8 regions.
const TERRAIN_V2_ROWS := 64

static var _sheets: Dictionary = {}


static func _hash(x: int, y: int) -> int:
	if ClassDB.class_exists("VvWorldArt"):
		return int(ClassDB.class_call_static("VvWorldArt", "hash", x, y))
	return _gd_hash(x, y)


static func _gd_hash(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


static func _shade(c: Color, f: float) -> Color:
	if ClassDB.class_exists("VvWorldArt"):
		return ClassDB.class_call_static("VvWorldArt", "shade", c, f)
	return _gd_shade(c, f)


static func _gd_shade(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0.0, 1.0), clampf(c.g * f, 0.0, 1.0), clampf(c.b * f, 0.0, 1.0), c.a)


static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(maxi(0, y), mini(img.get_height(), y + h)):
		for xx in range(maxi(0, x), mini(img.get_width(), x + w)):
			img.set_pixel(xx, yy, c)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var dx := (float(x) + 0.5 - cx) / maxf(rx, 0.001)
			var dy := (float(y) + 0.5 - cy) / maxf(ry, 0.001)
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, c)


static func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


# --- Authored sheet lookup ------------------------------------------------

static func _sheet(path: String) -> Texture2D:
	if _sheets.has(path):
		return _sheets[path]
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_sheets[path] = tex
	return tex


static func _frame(path: String, cols: int, col: int, row: int, fw := SHEET_FRAME, fh := SHEET_FRAME) -> Texture2D:
	var key := "%s|%d|%d|%d|%d|%d" % [path, cols, col, row, fw, fh]
	if ClassDB.class_exists("VvWorldArt"):
		key = str(ClassDB.class_call_static("VvWorldArt", "frame_key", path, cols, col, row, fw, fh))
	if _sheets.has(key):
		return _sheets[key]
	var tex := _sheet(path)
	var out: Texture2D = null
	if tex != null:
		var region := Rect2(posmod(col, cols) * fw, row * fh, fw, fh)
		if ClassDB.class_exists("VvWorldArt"):
			region = ClassDB.class_call_static("VvWorldArt", "atlas_region", col, row, cols, fw, fh)
		if region.end.x <= tex.get_width() and region.end.y <= tex.get_height():
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = region
			at.filter_clip = true
			out = at
	_sheets[key] = out
	return out


## Row order shared by every actor sheet: 0 down, 1 left, 2 right, 3 up.
static func dir_row(facing: Vector2) -> int:
	if ClassDB.class_exists("VvWorldArt"):
		return int(ClassDB.class_call_static("VvWorldArt", "dir_row", facing))
	return _gd_dir_row(facing)


static func _gd_dir_row(facing: Vector2) -> int:
	if facing.y < -0.5:
		return 3
	if facing.x < -0.5:
		return 1
	if facing.x > 0.5:
		return 2
	return 0


## Column of the first animated water frame in terrain-v2.png.
static func water_column(frame: int) -> int:
	if ClassDB.class_exists("VvWorldArt"):
		return int(ClassDB.class_call_static("VvWorldArt", "water_column", frame, TERRAIN_V2_COLS, WATER_FRAMES))
	return _gd_water_column(frame)


static func _gd_water_column(frame: int) -> int:
	return (TERRAIN_V2_COLS - WATER_FRAMES) + posmod(frame, WATER_FRAMES)


# --- Terrain atlas -------------------------------------------------------

static func tile_atlas() -> ImageTexture:
	var authored := _authored_atlas()
	if authored != null:
		return authored
	var img := _img(ATLAS_COLS * TILE, TILE)
	for id in range(ATLAS_COLS):
		_paint_tile(img, id)
	return _tex(img)


## Prefer the Aseprite-authored terrain atlas when it is present in the project.
## The procedural painter stays as a fallback for tests and stripped builds.
static func _authored_atlas() -> ImageTexture:
	const PATH := "res://assets/world/terrain/terrain.png"
	if not ResourceLoader.exists(PATH):
		return null
	var tex := load(PATH) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null or img.get_width() < ATLAS_COLS * TILE or img.get_height() < TILE:
		return null
	return ImageTexture.create_from_image(img)


static func _paint_tile(atlas: Image, id: int) -> void:
	var ox := id * TILE
	var base: Color
	match id:
		0: base = GRASS
		1: base = TREE
		2: base = ICE
		3: base = WIND
		4: base = TALL_GRASS
		5: base = ROAD
		6: base = WATER
		7: base = FLOWER
		8: base = RUINS
		9: base = STALL
		10: base = DOCK
		_: base = SAND
	for y in range(TILE):
		for x in range(TILE):
			var n := _hash(x + id * 7, y * 3 + id) % 100
			var c := base
			if n < 18:
				c = _shade(base, 0.88)
			elif n > 92:
				c = _shade(base, 1.10)
			_px(atlas, ox + x, y, c)
	match id:
		0:
			for i in range(6):
				var px := _hash(i, 11) % 14 + 1
				var py := _hash(i, 23) % 14 + 1
				_px(atlas, ox + px, py, _shade(GRASS, 0.75))
		1:
			_rect(atlas, ox + 6, 2, 4, 14, Color("#3d2c1c"))
			_ellipse(atlas, ox + 8.0, 6.0, 7.0, 5.0, Color("#1f3d28"))
			_ellipse(atlas, ox + 5.0, 4.0, 3.0, 2.5, Color("#2a5033"))
			_ellipse(atlas, ox + 11.0, 3.0, 3.0, 2.5, Color("#24472c"))
		5:
			for i in range(4):
				_px(atlas, ox + _hash(i, 3) % 16, _hash(i, 9) % 16, _shade(ROAD, 0.72))
		6:
			for i in range(3):
				var yy := 3 + i * 4
				_rect(atlas, ox + 2 + (i % 2) * 3, yy, 6, 1, Color("#4a7ca8"))
				_rect(atlas, ox + 8 - (i % 2) * 3, yy + 1, 5, 1, Color("#356a96"))
		4:
			for i in range(5):
				var bx := _hash(i, 5) % 13 + 1
				_rect(atlas, ox + bx, 8 - (i % 3), 1, 6 + (i % 2), Color("#3f8a4a"))
		7:
			for i in range(4):
				var fx := _hash(i, 17) % 13 + 1
				var fy := _hash(i, 29) % 13 + 1
				_px(atlas, ox + fx, fy, Color("#e08ab0") if i % 2 == 0 else Color("#e8d070"))
		8:
			for i in range(5):
				_px(atlas, ox + _hash(i, 2) % 16, _hash(i, 7) % 16, _shade(RUINS, 0.8))
		9:
			_rect(atlas, ox + 2, 6, 12, 8, _shade(STALL, 0.8))
			_rect(atlas, ox + 1, 3, 14, 4, Color("#b06a4a"))
		10:
			for i in range(4):
				_rect(atlas, ox + i * 4, 0, 1, 16, _shade(DOCK, 0.7))
		11:
			for i in range(5):
				_px(atlas, ox + _hash(i, 13) % 16, _hash(i, 19) % 16, _shade(SAND, 0.85))


# --- Actors --------------------------------------------------------------

static func shadow_texture() -> ImageTexture:
	var img := _img(14, 6)
	_ellipse(img, 7.0, 3.0, 6.5, 2.4, Color(0, 0, 0, 0.32))
	return _tex(img)


## Small world props from the Aseprite prop sheet (0 canopy shadow, 1 bush,
## 2 fern, 3 rock, 4 mushroom, 5 flowers, 6 stump, 7 log, 8 tall grass,
## 9 vines, 10 crystal, 11 lantern).
static func prop_texture(index: int) -> Texture2D:
	var i := clampi(index, 0, PROP_COUNT - 1)
	if ClassDB.class_exists("VvWorldArt"):
		i = int(ClassDB.class_call_static("VvWorldArt", "prop_index", index, PROP_COUNT))
	return _frame(PROPS_SHEET, PROPS_COLS, i % PROPS_COLS, floori(float(i) / float(PROPS_COLS)))


static func canopy_shadow_texture() -> Texture2D:
	return prop_texture(0)


static func _actor(skin: Color, hair: Color, cloth: Color, accent: Color, facing: Vector2, hat: bool) -> ImageTexture:
	var img := _img(16, 16)
	# Legs.
	_rect(img, 5, 13, 2, 3, _shade(cloth, 0.55))
	_rect(img, 9, 13, 2, 3, _shade(cloth, 0.55))
	# Body.
	_rect(img, 4, 8, 8, 6, cloth)
	_rect(img, 4, 8, 8, 1, _shade(cloth, 1.18))
	_rect(img, 3, 9, 1, 3, skin)
	_rect(img, 12, 9, 1, 3, skin)
	# Head.
	_rect(img, 4, 2, 8, 6, skin)
	_rect(img, 4, 1, 8, 2, hair)
	_rect(img, 3, 3, 1, 3, hair)
	_rect(img, 12, 3, 1, 3, hair)
	# Eyes shift with facing (down = both, left/right = one).
	var ex := 6
	var ex2 := 10
	var ey := 5
	if facing.x < 0.0:
		ex = 5
		ex2 = 8
	elif facing.x > 0.0:
		ex = 8
		ex2 = 11
	if facing.y < 0.0:
		ey = 4
	_rect(img, ex, ey, 1, 2, Color("#20242c"))
	_rect(img, ex2, ey, 1, 2, Color("#20242c"))
	if hat:
		_rect(img, 3, 0, 10, 2, accent)
		_rect(img, 2, 2, 12, 1, _shade(accent, 0.8))
	# Scarf accent.
	_rect(img, 4, 7, 8, 1, accent)
	return _tex(img)


static func player_texture(facing: Vector2, frame := 0) -> Texture2D:
	var art := _frame(HERO_SHEET, HERO_COLS, frame, dir_row(facing))
	if art != null:
		return art
	return _actor(SKIN, HAIR, TEAL, GOLD, facing, false)


const NPC_PALETTES: Array[Dictionary] = [
	{"skin": Color("#f0c8a0"), "hair": Color("#2a1c14"), "cloth": Color("#4a7ab0"), "accent": Color("#d8b478")},
	{"skin": Color("#f0c8a0"), "hair": Color("#e8e8e0"), "cloth": Color("#8a5a3a"), "accent": Color("#d8b478")},
	{"skin": Color("#e8b888"), "hair": Color("#3a2a1a"), "cloth": Color("#3a8a5a"), "accent": Color("#e0d070")},
	{"skin": Color("#f0c8a0"), "hair": Color("#1a1a28"), "cloth": Color("#7a4a8a"), "accent": Color("#c8c8d8")},
	{"skin": Color("#e8b888"), "hair": Color("#5a3a1a"), "cloth": Color("#b05a4a"), "accent": Color("#f0d8a0")},
]


static func npc_texture(variant: int, facing := Vector2.DOWN, frame := 0) -> Texture2D:
	var art := _frame(NPC_SHEET, NPC_COLS, dir_row(facing) * 3 + frame, posmod(variant, 8))
	if art != null:
		return art
	var palette_index := posmod(variant, NPC_PALETTES.size())
	if ClassDB.class_exists("VvWorldArt"):
		palette_index = int(ClassDB.class_call_static("VvWorldArt", "npc_palette_index", variant, NPC_PALETTES.size()))
	var pal: Dictionary = NPC_PALETTES[palette_index]
	return _actor(pal["skin"], pal["hair"], pal["cloth"], pal["accent"], facing, false)


static func enemy_texture(kind := 0, frame := 0) -> Texture2D:
	var art := _frame(ENEMY_SHEET, ENEMY_COLS, frame, posmod(kind, 4))
	if art != null:
		return art
	var img := _img(16, 16)
	_ellipse(img, 8.0, 9.0, 6.0, 5.5, Color("#4a8a3a"))
	_ellipse(img, 8.0, 7.0, 4.5, 3.5, Color("#5aa04a"))
	_rect(img, 5, 6, 2, 2, Color("#101810"))
	_rect(img, 9, 6, 2, 2, Color("#101810"))
	_rect(img, 7, 11, 2, 1, Color("#2a4a20"))
	return _tex(img)


static func trainer_texture(facing := Vector2.DOWN, frame := 0) -> Texture2D:
	var art := _frame(TRAINER_SHEET, TRAINER_COLS, frame, dir_row(facing))
	if art != null:
		return art
	var img := _img(16, 16)
	_rect(img, 4, 8, 8, 6, Color("#a03a3a"))
	_rect(img, 4, 2, 8, 6, SKIN)
	_rect(img, 3, 1, 10, 2, Color("#3a2020"))
	_rect(img, 6, 5, 1, 2, Color("#20242c"))
	_rect(img, 9, 5, 1, 2, Color("#20242c"))
	_rect(img, 5, 13, 2, 3, Color("#3a2a2a"))
	_rect(img, 9, 13, 2, 3, Color("#3a2a2a"))
	_rect(img, 4, 9, 8, 1, GOLD)
	return _tex(img)


static func chest_texture(opened := false) -> Texture2D:
	var art := _frame(CHEST_SHEET, CHEST_COLS, 1 if opened else 0, 0)
	if art != null:
		return art
	var img := _img(16, 16)
	_rect(img, 2, 6, 12, 2, Color("#4a3020"))
	_rect(img, 2, 8, 12, 6, Color("#8a5a30"))
	_rect(img, 2, 8, 12, 1, Color("#a8743a"))
	_rect(img, 2, 6, 12, 1, Color("#6a4426"))
	_rect(img, 7, 7, 2, 4, GOLD)
	_rect(img, 8, 9, 1, 1, Color("#2a1a0a"))
	return _tex(img)


static func crate_texture() -> ImageTexture:
	var img := _img(16, 16)
	_rect(img, 2, 3, 12, 11, Color("#7a5a30"))
	_rect(img, 2, 3, 12, 1, Color("#a87a44"))
	_rect(img, 3, 5, 10, 1, Color("#5a3f20"))
	_rect(img, 3, 10, 10, 1, Color("#5a3f20"))
	_rect(img, 7, 3, 2, 11, Color("#5a3f20"))
	_rect(img, 2, 13, 12, 1, Color("#3f2c14"))
	return _tex(img)


static func plate_texture() -> ImageTexture:
	var img := _img(16, 16)
	_rect(img, 2, 5, 12, 7, Color("#5a5a66"))
	_rect(img, 2, 5, 12, 1, Color("#8a8a96"))
	_rect(img, 4, 7, 8, 3, Color("#d8b478"))
	_rect(img, 6, 8, 4, 1, Color("#f0d8a0"))
	return _tex(img)


static func gate_texture() -> ImageTexture:
	var img := _img(16, 32)
	for i in range(4):
		_rect(img, 1 + i * 4, 0, 2, 32, Color("#6a4a2a"))
		_rect(img, 1 + i * 4, 0, 1, 32, Color("#8a663a"))
	_rect(img, 0, 4, 16, 2, Color("#4a3018"))
	_rect(img, 0, 24, 16, 2, Color("#4a3018"))
	return _tex(img)


static func portal_texture(frame := 0) -> Texture2D:
	var art := _frame(PORTAL_SHEET, PORTAL_COLS, frame, 0, 32, 48)
	if art != null:
		return art
	var img := _img(32, 24)
	_ellipse(img, 16.0, 14.0, 14.0, 8.0, Color("#1a4a5a"))
	_ellipse(img, 16.0, 14.0, 11.0, 6.0, Color("#2a7a8a"))
	_ellipse(img, 16.0, 14.0, 7.0, 3.6, Color("#4acaba"))
	_ellipse(img, 16.0, 13.0, 4.0, 2.0, Color("#a8f0e8"))
	return _tex(img)


static func sign_texture() -> ImageTexture:
	var img := _img(16, 16)
	_rect(img, 7, 9, 2, 7, Color("#5a3a1c"))
	_rect(img, 2, 3, 12, 7, Color("#8a5a30"))
	_rect(img, 2, 3, 12, 1, Color("#a8743a"))
	_rect(img, 4, 5, 8, 1, Color("#4a2a10"))
	_rect(img, 4, 7, 6, 1, Color("#4a2a10"))
	return _tex(img)


static func canopy_texture() -> ImageTexture:
	var img := _img(40, 28)
	_ellipse(img, 20.0, 14.0, 19.0, 12.0, Color(0.08, 0.20, 0.11, 0.92))
	_ellipse(img, 12.0, 10.0, 11.0, 8.0, Color(0.10, 0.26, 0.14, 0.95))
	_ellipse(img, 29.0, 12.0, 10.0, 8.0, Color(0.07, 0.18, 0.10, 0.95))
	_ellipse(img, 20.0, 8.0, 8.0, 5.0, Color(0.12, 0.30, 0.16, 0.9))
	return _tex(img)


static func crystal_texture() -> ImageTexture:
	var img := _img(12, 18)
	for y in range(18):
		var half := int(5.0 - absf(float(y) - 9.0) * 0.5)
		for x in range(6 - half, 6 + half):
			_px(img, x, y, Color("#7af0e0") if x < 6 else Color("#4acaba"))
	_rect(img, 5, 2, 1, 12, Color("#d8fff8"))
	return _tex(img)


static func light_gradient() -> ImageTexture:
	var img := _img(64, 64)
	for y in range(64):
		for x in range(64):
			var d := Vector2(float(x) + 0.5 - 32.0, float(y) + 0.5 - 32.0).length() / 32.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return _tex(img)
