class_name LegacyContent
extends RefCounted
## Resolves content documents from the editable resources under
## `resources/legacy/` and falls back to the frozen legacy JSON contract.
##
## Same pattern as the region scenes and the saved TileSet: the authored
## resource wins, the legacy file is the fallback, and a structural guard
## (`tests/data/run_legacy_content_tests.gd`) checks the resource stays usable
## without freezing it against hand edits.

const LEGACY_DIR := "res://data/legacy/v1/"

## Content documents moved to the editor. Rules documents (progression, flags,
## save codec, map/entity placement) stay in JSON.
const DOCUMENTS := {
	"party": "res://resources/legacy/party.tres",
	"items_skills": "res://resources/legacy/items_skills.tres",
	"quests": "res://resources/legacy/quests.tres",
	"dialogues": "res://resources/legacy/dialogues.tres",
}

static var _cache: Dictionary = {}


## The authored document when present, otherwise the legacy JSON file.
static func load_document(name: String) -> Dictionary:
	if _cache.has(name):
		return _cache[name]
	var data: Dictionary = {}
	var resource_path: String = DOCUMENTS.get(name, "")
	if resource_path != "" and ResourceLoader.exists(resource_path):
		var doc := load(resource_path) as LegacyContentDocument
		if doc != null and not doc.payload.is_empty():
			data = doc.payload
	if data.is_empty():
		data = read_legacy_json(name)
	_cache[name] = data
	return data


## Reads the frozen JSON contract directly (bake tool, guards, oracle tests).
static func read_legacy_json(name: String) -> Dictionary:
	var path := LEGACY_DIR + name + ".json"
	if ResourceLoader.exists(path):
		var resource: Variant = load(path)
		if resource is JSON:
			return (resource as JSON).data
	var handle := FileAccess.open(path, FileAccess.READ)
	if handle == null:
		push_error("LegacyContent: gagal membaca " + path)
		return {}
	var parsed: Variant = JSON.parse_string(handle.get_as_text())
	handle.close()
	return parsed as Dictionary if parsed is Dictionary else {}


## Tests that swap documents need a clean cache between cases.
static func reset_cache() -> void:
	_cache.clear()
