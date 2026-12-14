class_name RpgStageState
extends RefCounted
## Exact port of the legacy stage_state string
##   v1|f=..|e=..|t=..|c=..|coins=..|tonics=..|chart=..|report=..|sq=..|vg=..|fc=..
## Parsing follows save_codec.json literally: empty string changes nothing,
## parts without '=' are skipped, unknown keys ignored, fields apply left to
## right (later duplicates win), invalid numbers keep the previous value or
## fall back to the documented default, never to an invalid value.
##
## Port ke Rust (gdext): VvStageState memegang seluruh state dan aturan
## decode/encode/sanitasi. Field GDScript tetap sumber data yang terlihat oleh
## pemanggil (dites langsung), jadi shim menyinkronkan sebelum tiap panggilan
## dan menarik hasilnya kembali. Definisi katalog dikirim sebagai dokumen
## biasa lewat set_catalog. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).

const RustBridge = preload("res://core/rust_bridge.gd")

const FORMAT_VERSION := "v1"
const DEFAULT_COINS := 10
const DEFAULT_TONICS := 1
const MAX_TONICS := 9
const MAX_SQ := 3
const MAX_FC := 2

var catalog: RpgCatalog
var map_id := 0
var flags := 0
var enemies: Array[bool] = []
var trainers: Array[bool] = []
var crates: Array = []
var coins := DEFAULT_COINS
var tonics := DEFAULT_TONICS
var chart := false
var report := false
var sq := 0
var vg := false
var fc := 0

var _rust: Object = null
var _synced_catalog: RpgCatalog = null


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	if ClassDB.class_exists("VvStageState"):
		_rust = ClassDB.class_call_static("VvStageState", "create")
	_sync_catalog()
	reset()


func reset() -> void:
	if _rust != null:
		_rust.call("reset")
		_pull()
		return
	_gd_reset()


static func fresh(p_catalog: RpgCatalog) -> RpgStageState:
	return RpgStageState.new(p_catalog)


func set_map(index: int) -> void:
	if _rust != null:
		_sync()
		_rust.call("set_map", index)
		_pull()
		return
	_gd_set_map(index)


# --- Decode ------------------------------------------------------------

func decode(text: String) -> Dictionary:
	if _rust != null:
		_sync()
		var out: Dictionary = _rust.call("decode", text)
		_pull()
		return out
	return _gd_decode(text)


# --- Encode ------------------------------------------------------------

func encode() -> String:
	if _rust != null:
		_sync()
		return str(_rust.call("encode"))
	return _gd_encode()


# --- Derived views used by the UI and golden cases ---------------------

func enemy_count() -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("enemy_count"))
	return _gd_enemy_count()


func trainer_count() -> int:
	if _rust != null:
		_sync()
		return int(_rust.call("trainer_count"))
	return _gd_trainer_count()


func cleared_enemy_ids() -> Array[String]:
	if _rust != null:
		_sync()
		var ids: Array[String] = []
		for stable_id in _rust.call("cleared_enemy_ids"):
			ids.append(str(stable_id))
		return ids
	return _gd_cleared_enemy_ids()


func cleared_trainer_ids() -> Array[String]:
	if _rust != null:
		_sync()
		var ids: Array[String] = []
		for stable_id in _rust.call("cleared_trainer_ids"):
			ids.append(str(stable_id))
		return ids
	return _gd_cleared_trainer_ids()


func is_enemy_cleared(stable_id: String) -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("is_enemy_cleared", stable_id))
	return _gd_is_enemy_cleared(stable_id)


func set_enemy_cleared(stable_id: String, cleared: bool) -> bool:
	if _rust != null:
		_sync()
		var out := bool(_rust.call("set_enemy_cleared", stable_id, cleared))
		_pull()
		return out
	return _gd_set_enemy_cleared(stable_id, cleared)


## A crate standing on the Danau plate opens gate 2.
func gate_open(gate_map: int = 2) -> bool:
	if _rust != null:
		_sync()
		return bool(_rust.call("gate_open", gate_map))
	return _gd_gate_open(gate_map)


func crate_tile(map: int) -> Vector2i:
	if _rust != null:
		_sync()
		return _rust.call("crate_tile", map)
	return _gd_crate_tile(map)


func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("from_dict", data)
		_pull()
		return
	_gd_from_dict(data)


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_sync_catalog()
	_rust.call(
		"sync",
		map_id,
		flags,
		RustBridge.plain(enemies),
		RustBridge.plain(trainers),
		crates,
		coins,
		tonics,
		chart,
		report,
		sq,
		vg,
		fc
	)


func _sync_catalog() -> void:
	if catalog == _synced_catalog:
		return
	_synced_catalog = catalog
	if _rust == null:
		return
	var map_count := 0
	var map_widths: Array = []
	var map_heights: Array = []
	var enemies_catalog: Array = []
	var trainers_catalog: Array = []
	var crate_tiles: Array = []
	var plate_tiles: Array = []
	if catalog != null:
		map_count = catalog.map_count()
		enemies_catalog = catalog.all_enemies()
		trainers_catalog = catalog.all_trainers()
		for m in map_count:
			map_widths.append(catalog.map_width(m))
			map_heights.append(catalog.map_height(m))
			crate_tiles.append(catalog.crate_tiles_of_map(m))
			plate_tiles.append(catalog.plate_tiles_of_map(m))
	_rust.call(
		"set_catalog",
		catalog != null,
		map_count,
		map_widths,
		map_heights,
		enemies_catalog,
		trainers_catalog,
		crate_tiles,
		plate_tiles
	)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	map_id = int(state.get("map_id", map_id))
	flags = int(state.get("flags", flags))
	_fill_bits(enemies, state.get("enemies", []))
	_fill_bits(trainers, state.get("trainers", []))
	crates.clear()
	for group in RustBridge.plain(state.get("crates", [])):
		var row: Array = []
		for pair in RustBridge.plain(group):
			row.append(Vector2i(int(pair.x), int(pair.y)))
		crates.append(row)
	coins = int(state.get("coins", coins))
	tonics = int(state.get("tonics", tonics))
	chart = bool(state.get("chart", chart))
	report = bool(state.get("report", report))
	sq = int(state.get("sq", sq))
	vg = bool(state.get("vg", vg))
	fc = int(state.get("fc", fc))


func _fill_bits(target: Array[bool], values: Variant) -> void:
	target.clear()
	if not (values is Array):
		return
	for value in RustBridge.plain(values):
		target.append(bool(value))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_reset() -> void:
	map_id = 0
	flags = 0
	enemies.clear()
	trainers.clear()
	for i in _gd_enemy_total():
		enemies.append(false)
	for i in _gd_trainer_total():
		trainers.append(false)
	crates.clear()
	for m in _gd_map_count():
		var group: Array = []
		for tile in _gd_crate_tiles(m):
			group.append(Vector2i(int(tile[0]), int(tile[1])))
		crates.append(group)
	coins = DEFAULT_COINS
	tonics = DEFAULT_TONICS
	chart = false
	report = false
	sq = 0
	vg = false
	fc = 0


func _gd_set_map(index: int) -> void:
	map_id = clampi(index, 0, maxi(0, _gd_map_count() - 1))


func _gd_decode(text: String) -> Dictionary:
	if text == "":
		return RpgResult.ok({"changed": false})
	for part in text.split("|"):
		var separator := part.find("=")
		if separator < 0:
			continue
		var key := part.substr(0, separator)
		var value := part.substr(separator + 1)
		match key:
			"f":
				var parsed := _gd_parse_u8(value)
				if parsed >= 0:
					flags = parsed
			"e":
				_gd_apply_bits(enemies, value)
			"t":
				_gd_apply_bits(trainers, value)
			"c":
				_gd_apply_crates(value)
			"coins":
				var coin_value := _gd_parse_u16(value)
				coins = coin_value if coin_value >= 0 else DEFAULT_COINS
			"tonics":
				var tonic_value := _gd_parse_u8(value)
				tonics = mini(MAX_TONICS, tonic_value if tonic_value >= 0 else DEFAULT_TONICS)
			"chart":
				chart = value == "1"
			"report":
				report = value == "1"
			"sq":
				var sq_value := _gd_parse_u8(value)
				sq = mini(MAX_SQ, sq_value if sq_value >= 0 else 0)
			"vg":
				vg = value == "1"
			"fc":
				var fc_value := _gd_parse_u8(value)
				fc = mini(MAX_FC, fc_value if fc_value >= 0 else 0)
			_:
				pass
	_gd_sanitize_crates()
	return RpgResult.ok({"changed": true})


func _gd_apply_bits(bits: Array[bool], value: String) -> void:
	for i in bits.size():
		bits[i] = value.length() > i and value[i] == "1"


func _gd_apply_crates(value: String) -> void:
	var groups := value.split("/")
	if groups.size() > 1:
		for i in mini(groups.size(), crates.size()):
			crates[i] = _gd_parse_pairs(groups[i])
	else:
		if map_id >= 0 and map_id < crates.size():
			crates[map_id] = _gd_parse_pairs(value)
	_gd_sanitize_crates()


func _gd_parse_pairs(value: String) -> Array:
	var pairs: Array = []
	if value == "":
		return pairs
	for raw in value.split(";"):
		var parts := raw.split(",")
		if parts.size() != 2:
			continue
		var x: Variant = _gd_parse_i32(parts[0])
		var y: Variant = _gd_parse_i32(parts[1])
		if x == null or y == null:
			continue
		pairs.append(Vector2i(int(x), int(y)))
	return pairs


## Keep at most one pair per actual crate and clamp it into the map. The
## legacy sanitiser exists so a corrupted string can never place a crate
## outside its map or invent extra crates.
func _gd_sanitize_crates() -> void:
	for m in crates.size():
		var slots := _gd_crate_tiles(m).size()
		var group: Array = crates[m]
		var clean: Array = []
		for i in mini(slots, group.size()):
			var pair: Vector2i = group[i]
			clean.append(Vector2i(
				clampi(pair.x, 0, maxi(0, _gd_map_width(m) - 1)),
				clampi(pair.y, 0, maxi(0, _gd_map_height(m) - 1)),
			))
		crates[m] = clean


func _gd_encode() -> String:
	return "%s|f=%d|e=%s|t=%s|c=%s|coins=%d|tonics=%d|chart=%d|report=%d|sq=%d|vg=%d|fc=%d" % [
		FORMAT_VERSION, flags, _gd_bits_text(enemies), _gd_bits_text(trainers), _gd_crates_text(),
		coins, tonics, 1 if chart else 0, 1 if report else 0, sq, 1 if vg else 0, fc,
	]


func _gd_bits_text(bits: Array[bool]) -> String:
	var out := ""
	for bit in bits:
		out += "1" if bit else "0"
	return out


func _gd_crates_text() -> String:
	var groups: Array[String] = []
	for group in crates:
		var pairs: Array[String] = []
		for pair in group:
			pairs.append("%d,%d" % [pair.x, pair.y])
		groups.append(";".join(pairs))
	return "/".join(groups)


func _gd_enemy_count() -> int:
	if catalog == null:
		return 0
	var alive := 0
	for enemy in catalog.enemies_of_map(map_id):
		var offset := int(enemy.get("save_bit", {}).get("global_offset", -1))
		if offset >= 0 and offset < enemies.size() and not enemies[offset]:
			alive += 1
	return alive


func _gd_trainer_count() -> int:
	if catalog == null:
		return 0
	var alive := 0
	for trainer in catalog.trainers_of_map(map_id):
		var offset := int(trainer.get("save_bit", {}).get("global_offset", -1))
		if offset >= 0 and offset < trainers.size() and not trainers[offset]:
			alive += 1
	return alive


func _gd_cleared_enemy_ids() -> Array[String]:
	var ids: Array[String] = []
	if catalog == null:
		return ids
	for enemy in catalog.all_enemies():
		var offset := int(enemy.get("save_bit", {}).get("global_offset", -1))
		if offset >= 0 and offset < enemies.size() and enemies[offset]:
			ids.append(str(enemy.get("stable_id", "")))
	return ids


func _gd_cleared_trainer_ids() -> Array[String]:
	var ids: Array[String] = []
	if catalog == null:
		return ids
	for trainer in catalog.all_trainers():
		var offset := int(trainer.get("save_bit", {}).get("global_offset", -1))
		if offset >= 0 and offset < trainers.size() and trainers[offset]:
			ids.append(str(trainer.get("stable_id", "")))
	return ids


func _gd_is_enemy_cleared(stable_id: String) -> bool:
	if catalog == null:
		return false
	for enemy in catalog.all_enemies():
		if str(enemy.get("stable_id", "")) == stable_id:
			var offset := int(enemy.get("save_bit", {}).get("global_offset", -1))
			return offset >= 0 and offset < enemies.size() and enemies[offset]
	return false


func _gd_set_enemy_cleared(stable_id: String, cleared: bool) -> bool:
	if catalog == null:
		return false
	for enemy in catalog.all_enemies():
		if str(enemy.get("stable_id", "")) == stable_id:
			var offset := int(enemy.get("save_bit", {}).get("global_offset", -1))
			if offset >= 0 and offset < enemies.size():
				enemies[offset] = cleared
				return true
	return false


## A crate standing on the Danau plate opens gate 2.
func _gd_gate_open(gate_map: int = 2) -> bool:
	for plate in _gd_plate_tiles(gate_map):
		var tile := Vector2i(int(plate[0]), int(plate[1]))
		if gate_map < crates.size() and (crates[gate_map] as Array).has(tile):
			return true
	return false


func _gd_crate_tile(map: int) -> Vector2i:
	if map < 0 or map >= crates.size() or (crates[map] as Array).is_empty():
		return Vector2i(-1, -1)
	return crates[map][0]


func _gd_to_dict() -> Dictionary:
	var crate_rows: Array = []
	for group in crates:
		var row: Array = []
		for pair in group:
			row.append([pair.x, pair.y])
		crate_rows.append(row)
	return {
		"map_id": map_id,
		"flags": flags,
		"enemies": enemies.duplicate(),
		"trainers": trainers.duplicate(),
		"crates": crate_rows,
		"coins": coins,
		"tonics": tonics,
		"chart": chart,
		"report": report,
		"sq": sq,
		"vg": vg,
		"fc": fc,
	}


func _gd_from_dict(data: Dictionary) -> void:
	_gd_reset()
	map_id = int(data.get("map_id", 0))
	flags = int(data.get("flags", 0))
	var enemy_rows: Array = data.get("enemies", [])
	for i in mini(enemy_rows.size(), enemies.size()):
		enemies[i] = bool(enemy_rows[i])
	var trainer_rows: Array = data.get("trainers", [])
	for i in mini(trainer_rows.size(), trainers.size()):
		trainers[i] = bool(trainer_rows[i])
	var crate_rows: Array = data.get("crates", [])
	for m in mini(crate_rows.size(), crates.size()):
		var group: Array = []
		for pair in crate_rows[m]:
			group.append(Vector2i(int(pair[0]), int(pair[1])))
		crates[m] = group
	coins = int(data.get("coins", DEFAULT_COINS))
	tonics = clampi(int(data.get("tonics", DEFAULT_TONICS)), 0, MAX_TONICS)
	chart = bool(data.get("chart", false))
	report = bool(data.get("report", false))
	sq = clampi(int(data.get("sq", 0)), 0, MAX_SQ)
	vg = bool(data.get("vg", false))
	fc = clampi(int(data.get("fc", 0)), 0, MAX_FC)
	_gd_sanitize_crates()


# --- Small helpers -----------------------------------------------------

func _gd_map_count() -> int:
	return catalog.map_count() if catalog != null else 8


func _gd_map_width(map: int) -> int:
	return catalog.map_width(map) if catalog != null else 0


func _gd_map_height(map: int) -> int:
	return catalog.map_height(map) if catalog != null else 0


func _gd_enemy_total() -> int:
	return catalog.all_enemies().size() if catalog != null else 24


func _gd_trainer_total() -> int:
	return catalog.all_trainers().size() if catalog != null else 9


func _gd_crate_tiles(map: int) -> Array:
	return catalog.crate_tiles_of_map(map) if catalog != null else []


func _gd_plate_tiles(map: int) -> Array:
	return catalog.plate_tiles_of_map(map) if catalog != null else []


## Rust u8::from_str: optional '+', decimal digits only, 0..255.
static func _gd_parse_u8(text: String) -> int:
	var value := _gd_parse_unsigned(text, 255)
	return value


static func _gd_parse_u16(text: String) -> int:
	return _gd_parse_unsigned(text, 65535)


static func _gd_parse_unsigned(text: String, limit: int) -> int:
	var digits := text
	if digits.begins_with("+"):
		digits = digits.substr(1)
	if digits == "":
		return -1
	for i in digits.length():
		if digits[i] < "0" or digits[i] > "9":
			return -1
	var value := int(digits)
	if value < 0 or value > limit:
		return -1
	return value


## Rust i32::from_str: optional '-', decimal digits, no spaces.
static func _gd_parse_i32(text: String) -> Variant:
	var digits := text
	var negative := false
	if digits.begins_with("-"):
		negative = true
		digits = digits.substr(1)
	elif digits.begins_with("+"):
		digits = digits.substr(1)
	if digits == "":
		return null
	for i in digits.length():
		if digits[i] < "0" or digits[i] > "9":
			return null
	var value := int(digits)
	if negative:
		value = -value
	if value < -2147483648 or value > 2147483647:
		return null
	return value
