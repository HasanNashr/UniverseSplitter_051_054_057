class_name DevelopmentPreview
extends RefCounted
## Shared switch for reversible candidate-art previews.
##
## Candidates are the default in editor, milestone exports and QA runs.
## Headless runs and the approved production preset use approved resources, and
## --legacy-art (or VV_LEGACY_ART=1) restores them explicitly.
##
## See AGENTS.md, "Visibilitas fitur pengembangan".
##
## Port ke Rust (gdext): VvDevelopmentPreview memegang keputusan murni
## (headless/legacy/editor/qa). Probe lingkungan tetap di sini; bila ekstensi
## tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd).


static func candidates_enabled() -> bool:
	if ClassDB.class_exists("VvDevelopmentPreview"):
		return ClassDB.class_call_static(
			"VvDevelopmentPreview", "candidates_enabled",
			DisplayServer.get_name(), legacy_requested(),
			_has_preview_presentation(), OS.has_feature("qa_bridge"))
	return _gd_candidates_enabled()


static func legacy_requested() -> bool:
	if ClassDB.class_exists("VvDevelopmentPreview"):
		return ClassDB.class_call_static(
			"VvDevelopmentPreview", "legacy_requested",
			OS.get_environment("VV_LEGACY_ART"), Array(OS.get_cmdline_user_args()))
	return _gd_legacy_requested()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_candidates_enabled() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if _gd_legacy_requested():
		return false
	return _has_preview_presentation() or OS.has_feature("qa_bridge")


static func _has_preview_presentation() -> bool:
	return OS.has_feature("editor") or OS.has_feature("vv_presentation")


static func _gd_legacy_requested() -> bool:
	if OS.get_environment("VV_LEGACY_ART") == "1":
		return true
	for arg in OS.get_cmdline_user_args():
		if arg == "--legacy-art":
			return true
	return false
