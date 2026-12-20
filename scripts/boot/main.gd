extends Node
## Entry scene: hands the root over to the App autoload.

##
## Port ke Rust (gdext): keputusan preview antarmuka dipegang VvMain bila
## ekstensi dimuat; jika tidak, jalur jatuh ke implementasi GDScript asli
## (_gd_).

## Local F5 and the playable milestone presets turn on the current interfaces.
## Headless suites keep the documented defaults. `VV_LEGACY=1` or an
## explicit `-- --legacy` user argument restores the legacy interfaces.
const RustBridge = preload("res://core/rust_bridge.gd")
const PREVIEW_ON := "[DEV] Interface preview ON: Vector Flow, Battle and Exploration V2 (VV_LEGACY=1 for legacy)."
const PREVIEW_OFF := "[DEV] Interface preview OFF: legacy interfaces."


func _ready() -> void:
	_apply_dev_preview()
	App.mount(self)


func _apply_dev_preview() -> void:
	var mode := _preview_mode(
		OS.has_feature("editor") or OS.has_feature("vv_presentation"),
		DisplayServer.get_name() == "headless",
		OS.get_environment("VV_LEGACY") == "1",
		"--legacy" in OS.get_cmdline_user_args()
	)
	RustBridge.log_startup_backend(ClassDB.class_exists("VvMain"))
	if bool(mode.get("legacy", false)):
		print(PREVIEW_OFF)
		return
	if not bool(mode.get("apply", false)):
		return
	for setting in _preview_settings():
		ProjectSettings.set_setting(setting, true)
	ProjectSettings.set_setting(App.EXPLORATION_V2_SETTING, true)
	print(PREVIEW_ON)


# --- Jembatan Rust / fallback GDScript ---------------------------------

func _preview_mode(is_editor: bool, is_headless: bool, legacy_env: bool, legacy_arg: bool) -> Dictionary:
	if ClassDB.class_exists("VvMain"):
		return ClassDB.class_call_static(
			"VvMain", "preview_mode", is_editor, is_headless, legacy_env, legacy_arg
		)
	return _gd_preview_mode(is_editor, is_headless, legacy_env, legacy_arg)


func _preview_settings() -> Array:
	if ClassDB.class_exists("VvMain"):
		return ClassDB.class_call_static("VvMain", "preview_settings")
	return _gd_preview_settings()


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_preview_mode(is_editor: bool, is_headless: bool, legacy_env: bool, legacy_arg: bool) -> Dictionary:
	var eligible := is_editor and not is_headless
	var legacy := eligible and (legacy_env or legacy_arg)
	return {"apply": eligible and not legacy, "legacy": legacy}


func _gd_preview_settings() -> Array:
	return [
		"vector_flow/use_v2",
		"vector_flow/use_battle_v2",
		"vector_flow/use_regional_composition",
		"vector_flow/use_hd2d_lighting",
	]
