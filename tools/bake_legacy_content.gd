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

const LegacyContent = preload("res://core/data/legacy_content.gd")
const LegacyContentDocument = preload("res://core/data/legacy_content_document.gd")


func _init() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://resources/legacy"))
	var baked := 0
	for name in LegacyContent.DOCUMENTS:
		var path: String = LegacyContent.DOCUMENTS[name]
		if FileAccess.file_exists(path) and not force:
			print("SKIP %s: sudah ada (pakai --force untuk menimpa)" % path)
			continue
		var payload := LegacyContent.read_legacy_json(name)
		if payload.is_empty():
			push_error("Dokumen legacy kosong/tidak terbaca: " + name)
			continue
		var doc := LegacyContentDocument.new()
		doc.document = name
		doc.contract_version = str(payload.get("contract_version", ""))
		doc.schema = str(payload.get("schema", ""))
		doc.payload = payload
		var err := ResourceSaver.save(doc, path)
		if err != OK:
			push_error("Gagal menyimpan %s (error %d)" % [path, err])
			continue
		baked += 1
	print("LEGACY CONTENT BAKE: %d dokumen tersimpan" % baked)
	quit(0)
