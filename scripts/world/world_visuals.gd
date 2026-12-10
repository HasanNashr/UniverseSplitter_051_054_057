extends RefCounted
## Asset lookup for the high-density presentation. No terrain collision changes.
const Art = preload("res://scripts/battle/combat_art.gd")
const ACTOR := "res://assets/world/actors/vektor-field.png"
const NPC := "res://assets/world/actors/npcs.png"
const PROPS := "res://assets/world/props/landmarks.png"
const TERRAIN := "res://assets/world/terrain/terrain-v2.png"

static func hero(facing: Vector2, walk: bool) -> Texture2D:
	var direction := 0
	if facing.y < -0.5: direction = 3
	elif facing.x < -0.5: direction = 1
	elif facing.x > 0.5: direction = 2
	return Art.texture_at(ACTOR, 4, 2, direction + (4 if walk else 0))

static func npc(record: Dictionary) -> Texture2D:
	var label := str(record.get("name", "")).to_lower()
	var index := posmod(int(record.get("variant", 0)), 5)
	if "kakek" in label: index = 1
	elif "kapten" in label or "nelayan" in label: index = 5
	elif "pedagang" in label: index = 6
	elif "penjaga" in label or "pengawas" in label: index = 7
	return Art.texture_at(NPC, 4, 2, index)

static func prop(index: int) -> Texture2D:
	return Art.texture_at(PROPS, 4, 2, clampi(index, 0, 7))
