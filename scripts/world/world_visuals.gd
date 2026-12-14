extends RefCounted
## Asset lookup for the high-density presentation. No terrain collision changes.
const Art = preload("res://scripts/battle/combat_art.gd")
const ACTOR := "res://assets/world/actors/vektor-field.png"
const NPC := "res://assets/world/actors/npcs.png"
const PROPS := "res://assets/world/props/landmarks.png"
const TERRAIN := "res://assets/world/terrain/terrain-v2.png"

## Port ke Rust (gdext): VvWorldVisuals memegang keputusan murni (arah/frame
## hero, indeks archetype NPC, slug override per-NPC, clamp prop). Texture
## loading dan cache tetap di sini; bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (_gd).
static var _rust: Object = null


static func _ensure_rust() -> void:
	if _rust == null and ClassDB.class_exists("VvWorldVisuals"):
		_rust = ClassDB.class_call_static("VvWorldVisuals", "create")


static func hero(facing: Vector2, walk: bool) -> Texture2D:
	_ensure_rust()
	var frame := _gd_hero_frame(facing, walk)
	if _rust != null:
		frame = int(_rust.call("hero_frame", facing, walk))
	return Art.texture_at(ACTOR, 4, 2, frame)

static func npc(record: Dictionary) -> Texture2D:
	var override := npc_override(record)
	if override != null:
		return override
	_ensure_rust()
	var index := _gd_npc_index(record)
	if _rust != null:
		index = int(_rust.call("npc_index", record))
	return Art.texture_at(NPC, 4, 2, index)


const NPC_OVERRIDE_DIR := "res://assets/world/actors/npc/"
const NPC_OVERRIDE_SUFFIX := "_field.png"

static var _npc_override_cache: Dictionary = {}


## Per-NPC field artwork resolved by stable ID before the shared archetype.
## Candidate art is the normal editor/QA presentation; production, headless and
## --legacy-art keep the shared npcs.png sheet.
static func npc_override(record: Dictionary) -> Texture2D:
	if not DevelopmentPreview.candidates_enabled():
		return null
	var stable_id := str(record.get("stable_id", ""))
	if stable_id.count(":") < 2:
		return null
	if _npc_override_cache.has(stable_id):
		return _npc_override_cache[stable_id]
	_ensure_rust()
	var slug := _gd_npc_override_slug(stable_id)
	if _rust != null:
		slug = str(_rust.call("npc_override_slug", stable_id))
	var path := NPC_OVERRIDE_DIR + slug + NPC_OVERRIDE_SUFFIX
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_npc_override_cache[stable_id] = tex
	return tex

static func prop(index: int) -> Texture2D:
	_ensure_rust()
	var clamped := _gd_prop_index(index)
	if _rust != null:
		clamped = int(_rust.call("prop_index", index))
	return Art.texture_at(PROPS, 4, 2, clamped)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_hero_frame(facing: Vector2, walk: bool) -> int:
	var direction := 0
	if facing.y < -0.5: direction = 3
	elif facing.x < -0.5: direction = 1
	elif facing.x > 0.5: direction = 2
	return direction + (4 if walk else 0)


static func _gd_npc_index(record: Dictionary) -> int:
	var label := str(record.get("name", "")).to_lower()
	var index := posmod(int(record.get("variant", 0)), 5)
	if "kakek" in label: index = 1
	elif "kapten" in label or "nelayan" in label: index = 5
	elif "pedagang" in label: index = 6
	elif "penjaga" in label or "pengawas" in label: index = 7
	return index


static func _gd_npc_override_slug(stable_id: String) -> String:
	# npc:<region>:<index>-<slug>  ->  <slug>
	var suffix := stable_id.get_slice(":", 2)
	var dash := suffix.find("-")
	if dash >= 0:
		suffix = suffix.substr(dash + 1)
	return suffix.replace("-", "_")


static func _gd_prop_index(index: int) -> int:
	return clampi(index, 0, 7)
