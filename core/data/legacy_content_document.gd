class_name LegacyContentDocument
extends Resource
## Editor-authored copy of one legacy content document.
##
## Generated from `data/legacy/v1/<name>.json` by
## `tools/bake_legacy_content.gd`; afterwards the .tres under `resources/legacy/`
## is the authoring surface (payload is editable in the Inspector). The legacy
## JSON stays in the repo as the frozen contract and as the fallback when a
## document is missing.
##
## Port ke Rust (gdext): properti @export tetap menjadi permukaan editor/.tres.
## Saat ekstensi dimuat, instance ini memegang VvLegacyContentDocument: getter
## membaca dari mirror Rust dan setiap setter memanggil _sync() lebih dulu.
## Tanpa ekstensi, properti memakai storage GDScript asli (_document, dst).

# Mirror Rust (dibuat lewat factory create di _init).
var _rust: Object = null

# Storage GDScript asli (fallback saat ekstensi tidak dimuat).
var _document := ""
var _contract_version := ""
var _schema := ""
var _payload: Dictionary = {}

## Legacy document name, e.g. "party" or "dialogues".
@export var document: String:
	get:
		if _rust != null:
			return str(_rust.call("document"))
		return _document
	set(value):
		_document = value
		_sync()

@export var contract_version: String:
	get:
		if _rust != null:
			return str(_rust.call("contract_version"))
		return _contract_version
	set(value):
		_contract_version = value
		_sync()

@export var schema: String:
	get:
		if _rust != null:
			return str(_rust.call("schema"))
		return _schema
	set(value):
		_schema = value
		_sync()

## The whole parsed document, same shape the runtime used to read from JSON.
@export var payload: Dictionary:
	get:
		if _rust != null:
			return _rust.call("payload") as Dictionary
		return _payload
	set(value):
		_payload = value
		_sync()


func _init() -> void:
	_rebuild_rust()


func _rebuild_rust() -> void:
	_rust = null
	if not ClassDB.class_exists("VvLegacyContentDocument"):
		return
	_rust = ClassDB.class_call_static(
		"VvLegacyContentDocument", "create", _document, _contract_version, _schema, _payload
	)


## Dorong state GDScript ke mirror Rust. Mengembalikan false bila mirror tidak
## tersedia (pakai storage GDScript).
func _sync() -> bool:
	if _rust == null:
		return false
	_rust.call("set_data", _document, _contract_version, _schema, _payload)
	return true
