extends RefCounted
## Original artwork library. All textures/regions are cached once; presentation only.
##
## Port ke Rust (gdext): VvCombatArt memegang pemuatan tekstur, pemotongan
## atlas dan cache-nya. Shim membuat satu instance helper di static var dan
## jatuh ke implementasi GDScript asli (_gd) bila ekstensi tidak dimuat.
const BACKGROUND := "res://assets/battle/biomes.png"
const PARTY := "res://assets/battle/party-pixel.png"
const ENEMIES := "res://assets/battle/enemies-pixel.png"
static var _textures: Dictionary = {}
static var _rust: Object = null


static func _rust_helper() -> Object:
	if _rust == null and ClassDB.class_exists("VvCombatArt"):
		_rust = ClassDB.class_call_static("VvCombatArt", "create")
	return _rust


static func texture_at(path: String, columns: int, rows: int, index: int) -> Texture2D:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("texture_at", path, columns, rows, index)
	return _gd_texture_at(path, columns, rows, index)


static func backdrop(region: int) -> Texture2D:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("backdrop", region)
	return _gd_backdrop(region)


static func hero(index: int) -> Texture2D:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("hero", index)
	return _gd_hero(index)


static func foe(kind: int, awakened: bool = false) -> Texture2D:
	var helper := _rust_helper()
	if helper != null:
		return helper.call("foe", kind, awakened)
	return _gd_foe(kind, awakened)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_texture_at(path: String, columns: int, rows: int, index: int) -> Texture2D:
	var key := "%s:%d" % [path, index]
	if _textures.has(key):
		return _textures[key]
	if not ResourceLoader.exists(path):
		return null
	var source := load(path) as Texture2D
	if source == null:
		return null
	var cell := Vector2(floorf(float(source.get_width()) / columns), floorf(float(source.get_height()) / rows))
	var x := index % columns
	var y := int(index / float(columns))
	var art := AtlasTexture.new()
	art.atlas = source
	art.region = Rect2(Vector2(x, y) * cell, cell)
	art.filter_clip = true
	_textures[key] = art
	return art


static func _gd_backdrop(region: int) -> Texture2D:
	var biome := 0
	match region:
		3: biome = 1
		4, 5: biome = 2
		6, 7: biome = 3
	return _gd_texture_at(BACKGROUND, 2, 2, biome)


static func _gd_hero(index: int) -> Texture2D:
	return _gd_texture_at(PARTY, 2, 2, clampi(index, 0, 3))


static func _gd_foe(kind: int, awakened: bool = false) -> Texture2D:
	return _gd_texture_at(ENEMIES, 4, 2, 7 if kind == 4 and awakened else clampi(kind, 0, 6))
