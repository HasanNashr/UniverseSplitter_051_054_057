extends SceneTree
## Focused NPC artwork binding tests (M7.8).
##
## Run headless for the fallback contract and windowed for the candidate
## contract (the shared DevelopmentPreview gate is off in headless runs):
##
##   <godot> --headless --path . -s tests/assets/run_npc_art_tests.gd
##   <godot> --path . -s tests/assets/run_npc_art_tests.gd
##   <godot> --path . -s tests/assets/run_npc_art_tests.gd -- --legacy-art
##
## It checks stable-ID resolution, the dialogue speaker-key map, Kakek's
## preserved portrait, the P1/P2 fallback and the explicit legacy override.

const Visuals = preload("res://scripts/world/world_visuals.gd")
const DIALOGUE_SCENE := "res://scenes/ui/v2/ExplorationDialogue.tscn"
const SHARED_NPC_SHEET := "res://assets/world/actors/npcs.png"

const P0_FIELD := {
	"npc:00-kampung-vektor:00-kakek-vektor": "kakek_vektor",
	"npc:01-hutan-titik:02-penjaga-arus": "penjaga_arus",
	"npc:03-gua-proyeksi:00-penjaga-kristal": "penjaga_kristal",
	"npc:04-reruntuhan-resonansi:00-juru-gema": "juru_gema",
	"npc:05-menara-prisma:00-murid-prisma": "murid_prisma",
	"npc:06-pasar-titik:01-pedagang-titik": "pedagang_titik",
	"npc:07-pelabuhan-titik:02-juru-catat-pelabuhan": "juru_catat_pelabuhan",
	"npc:07-pelabuhan-titik:04-kapten-perahu": "kapten_perahu",
	"npc:07-pelabuhan-titik:05-penjaga-mercusuar": "penjaga_mercusuar",
}

const PORTRAITS := [
	"Penjaga Arus", "Penjaga Kristal", "Juru Gema", "Murid Prisma",
	"Pedagang Titik", "Juru Catat Pelabuhan", "Kapten Perahu",
	"Penjaga Mercusuar", "Penginapan Vektor", "Penjaga Gerbang",
	"Ibu Pasar", "Pengelola Kolam", "Penambang Hilang", "Arkeolog Gema",
	"Penginapan Pasar", "Pedagang Kain", "Penjual Rempah",
	"Penginapan Pelabuhan", "Anak Dermaga", "Juru Peta Laut",
]

var _passed := 0
var _failed := 0


func _init() -> void:
	var candidate: bool = DevelopmentPreview.candidates_enabled()
	print("MODE candidates=%s legacy=%s headless=%s" % [
		candidate, DevelopmentPreview.legacy_requested(),
		DisplayServer.get_name() == "headless"])
	var npcs := _npcs()
	_test_field_binding(npcs, candidate)
	_test_portraits(candidate)
	print("NPC ART TESTS: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _npcs() -> Dictionary:
	var text := FileAccess.get_file_as_string("res://data/legacy/v1/entities.json")
	var data: Dictionary = JSON.parse_string(text)
	var out := {}
	for npc: Dictionary in data["npcs"]:
		out[str(npc["stable_id"])] = npc
	return out


func _test_field_binding(npcs: Dictionary, candidate: bool) -> void:
	for stable_id: String in P0_FIELD:
		var npc: Dictionary = npcs.get(stable_id, {})
		_check(not npc.is_empty(), "NPC exists %s" % stable_id)
		var tex: Texture2D = Visuals.npc(npc)
		if candidate:
			var expected := "res://assets/world/actors/npc/%s_field.png" % P0_FIELD[stable_id]
			_check(tex != null and tex.resource_path == expected,
				"P0 field resolves %s -> %s (got %s)" % [stable_id, expected, _path(tex)])
		else:
			_check(_is_shared(tex), "P0 field falls back to shared sheet %s (got %s)" % [stable_id, _path(tex)])
	for stable_id: String in npcs:
		if P0_FIELD.has(stable_id):
			continue
		var tex: Texture2D = Visuals.npc(npcs[stable_id])
		_check(_is_shared(tex), "non-P0 keeps shared archetype %s (got %s)" % [stable_id, _path(tex)])


func _test_portraits(candidate: bool) -> void:
	var packed := load(DIALOGUE_SCENE) as PackedScene
	_check(packed != null, "dialogue scene loads")
	if packed == null:
		return
	var dialogue: Node = packed.instantiate()
	var approved: Dictionary = dialogue.get("speaker_portraits")
	var provisional: Dictionary = dialogue.get("candidate_speaker_portraits")
	_check(approved.has("Kakek Vektor"), "Kakek portrait stays in the approved map")
	_check(_path(approved.get("Kakek Vektor")) == "res://assets/ui/portraits/kakek.svg",
		"Kakek portrait is still kakek.svg (got %s)" % _path(approved.get("Kakek Vektor")))
	_check(not provisional.has("Kakek Vektor"), "Kakek is not overridden by a candidate")
	_check(not provisional.has("Musafir"), "no portrait for either Musafir")
	for speaker: String in PORTRAITS:
		_check(provisional.has(speaker), "candidate portrait key exists: %s" % speaker)
		var expected := "res://assets/ui/portraits/npc/%s_portrait.png" % speaker.to_lower().replace(" ", "_")
		_check(_path(provisional.get(speaker)) == expected,
			"portrait path %s -> %s (got %s)" % [speaker, expected, _path(provisional.get(speaker))])
	for speaker: String in ["Anak Pasar", "Musafir", "Anak Vektor"]:
		_check(not provisional.has(speaker), "unrequested speaker has no candidate: %s" % speaker)
	var kristal: String = "Penjaga Kristal"
	if candidate:
		_check(dialogue.call("portrait_for", kristal) == provisional.get(kristal), "gate ON resolves the candidate portrait")
	else:
		_check(dialogue.call("portrait_for", kristal) == null, "gate OFF resolves no provisional portrait")
	_check(dialogue.call("portrait_for", "Kakek Vektor") == approved.get("Kakek Vektor"), "Kakek resolves in every mode")
	_check(dialogue.call("portrait_for", "Anak Vektor") == null, "unrequested speaker falls back to no portrait")
	dialogue.free()


func _is_shared(tex: Texture2D) -> bool:
	if ClassDB.class_exists("VvNpcArtRunTests"):
		return ClassDB.class_call_static("VvNpcArtRunTests", "is_shared", tex)
	return _gd_is_shared(tex)


func _gd_is_shared(tex: Texture2D) -> bool:
	return tex is AtlasTexture and (tex as AtlasTexture).atlas != null \
		and (tex as AtlasTexture).atlas.resource_path == SHARED_NPC_SHEET


func _path(tex: Variant) -> String:
	if ClassDB.class_exists("VvNpcArtRunTests"):
		return ClassDB.class_call_static("VvNpcArtRunTests", "path", tex)
	return _gd_path(tex)


func _gd_path(tex: Variant) -> String:
	if tex is Texture2D:
		return (tex as Texture2D).resource_path
	return "<null>"


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", label)
