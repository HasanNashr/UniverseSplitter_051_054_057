extends Node
## Entry scene: hands the root over to the App autoload.

## Local development preview: an F5 run from the Godot editor turns on the
## newest interfaces without touching flags by hand. Exported builds (Web
## Release included) never carry the "editor" feature, and headless runs (the
## automated suites) keep the documented defaults. `VV_LEGACY=1` or a
## `-- --legacy` user argument restores the legacy interfaces.
const PREVIEW_ON := "[DEV] Interface preview ON: Vector Flow, Battle and Exploration V2 (VV_LEGACY=1 for legacy)."
const PREVIEW_OFF := "[DEV] Interface preview OFF: legacy interfaces."


func _ready() -> void:
	_apply_dev_preview()
	App.mount(self)


func _apply_dev_preview() -> void:
	if not OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	if OS.get_environment("VV_LEGACY") == "1" or "--legacy" in OS.get_cmdline_user_args():
		print(PREVIEW_OFF)
		return
	ProjectSettings.set_setting("vector_flow/use_v2", true)
	ProjectSettings.set_setting("vector_flow/use_battle_v2", true)
	ProjectSettings.set_setting("vector_flow/use_regional_composition", true)
	ProjectSettings.set_setting("vector_flow/use_hd2d_lighting", true)
	ProjectSettings.set_setting(App.EXPLORATION_V2_SETTING, true)
	print(PREVIEW_ON)
