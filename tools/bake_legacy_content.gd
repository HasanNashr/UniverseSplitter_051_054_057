extends SceneTree
## Bake legacy content documents into editable Godot resources.
##
## Writes one `LegacyContentDocument` .tres per content document (party,
## items_skills, quests, dialogues) under `resources/legacy/`. The runtime then
## reads the resource through `LegacyContent.load_document()` and keeps the
## legacy JSON only as fallback/contract.
##
## Run from the repo root:
##   godot --headless --path . -s tools/bake_legacy_content.gd
##   godot --headless --path . -s tools/bake_legacy_content.gd -- --force
##
## Without --force an existing resource is skipped: generation never
## overwrites edits made in the Inspector.
##
## Port ke Rust (gdext): VvBakeLegacyContent memegang logika murni (parse
## argumen, kebijakan skip, field kontrak dokumen). Skrip ini tetap memegang
## file access dan ResourceSaver; tanpa ekstensi fungsi jatuh ke implementasi
## GDScript asli (_gd_).

const LegacyContent = preload("res://core/data/legacy_content.gd")
const LegacyContentDocument = preload("res://core/data/legacy_content_document.gd")


func _init() -> void:
	var force := _force_requested(OS.get_cmdline_user_args())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://resources/legacy"))
	var baked := 0
	for name in LegacyContent.DOCUMENTS:
		var path: String = LegacyContent.DOCUMENTS[name]
		if _skip_existing(FileAccess.file_exists(path), force):
			print("SKIP %s: sudah ada (pakai --force untuk menimpa)" % path)
			continue
		var payload := LegacyContent.read_legacy_json(name)
		if payload.is_empty():
			push_error("Dokumen legacy kosong/tidak terbaca: " + name)
			continue
		var doc := LegacyContentDocument.new()
		doc.document = name
		var fields := _document_fields(payload)
		doc.contract_version = str(fields["contract_version"])
		doc.schema = str(fields["schema"])
		doc.payload = payload
		var err := ResourceSaver.save(doc, path)
		if err != OK:
			push_error("Gagal menyimpan %s (error %d)" % [path, err])
			continue
		baked += 1
	print("LEGACY CONTENT BAKE: %d dokumen tersimpan" % baked)
	quit(0)


## --- Delegasi Rust + implementasi GDScript asli (fallback) ---


func _force_requested(args: PackedStringArray) -> bool:
	if ClassDB.class_exists("VvBakeLegacyContent"):
		return ClassDB.class_call_static("VvBakeLegacyContent", "force_requested", args)
	return _gd_force_requested(args)


func _skip_existing(exists: bool, force: bool) -> bool:
	if ClassDB.class_exists("VvBakeLegacyContent"):
		return ClassDB.class_call_static("VvBakeLegacyContent", "skip_existing", exists, force)
	return _gd_skip_existing(exists, force)


func _document_fields(payload: Dictionary) -> Dictionary:
	if ClassDB.class_exists("VvBakeLegacyContent"):
		return ClassDB.class_call_static("VvBakeLegacyContent", "document_fields", payload)
	return _gd_document_fields(payload)


func _gd_force_requested(args: PackedStringArray) -> bool:
	return args.has("--force")


func _gd_skip_existing(exists: bool, force: bool) -> bool:
	return exists and not force


func _gd_document_fields(payload: Dictionary) -> Dictionary:
	return {
		"contract_version": payload.get("contract_version", ""),
		"schema": payload.get("schema", ""),
	}
