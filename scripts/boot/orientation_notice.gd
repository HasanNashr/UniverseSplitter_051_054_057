extends CanvasLayer
## Lightweight landscape-orientation notice for portrait viewports.
##
## Browser orientation locking is not universally available, so the game shows
## a visual hint instead of depending on it. The notice never pauses the tree,
## changes gameplay state, touches saves or blocks input - it is a hint layered
## above the scene, shown only in portrait on web/mobile (or when forced for
## QA). Portrait support itself is deferred; landscape is the supported target.
##
## Port ke Rust (gdext): kelayakan tampil dan metrik skala dipegang
## VvOrientationNotice bila ekstensi dimuat; jika tidak, jalur jatuh ke
## implementasi GDScript asli (_gd_).

@export var force_for_qa := false

@onready var _panel: PanelContainer = $Root/Center/Panel
@onready var _title: Label = $Root/Center/Panel/Box/Title
@onready var _hint: Label = $Root/Center/Panel/Box/Hint


func _ready() -> void:
	layer = 128
	get_viewport().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var viewport := get_viewport().get_visible_rect().size
	visible = _should_show(
		viewport,
		force_for_qa,
		OS.has_feature("web"),
		OS.has_feature("mobile"),
		OS.get_environment("VV_FORCE_ORIENTATION_NOTICE") == "1"
	)
	if visible:
		_rescale(viewport)


## The interface is authored for a 1280x720 logical viewport, so a portrait
## window can map to a very different logical size depending on the current
## content scale. Size the hint in physical pixels instead of trusting the
## logical font size: density = physical px per logical px.
func _rescale(viewport: Vector2) -> void:
	var metrics := _rescale_metrics(viewport, Vector2(get_window().size))
	if not bool(metrics.get("valid", false)):
		return
	_title.add_theme_font_size_override("font_size", int(metrics["title_size"]))
	_hint.add_theme_font_size_override("font_size", int(metrics["hint_size"]))
	_panel.custom_minimum_size.x = float(metrics["panel_width"])


# --- Jembatan Rust / fallback GDScript ---------------------------------

func _should_show(viewport: Vector2, force_qa: bool, is_web: bool, is_mobile: bool, env_force: bool) -> bool:
	if ClassDB.class_exists("VvOrientationNotice"):
		return ClassDB.class_call_static(
			"VvOrientationNotice", "should_show", viewport, force_qa, is_web, is_mobile, env_force
		)
	return _gd_should_show(viewport, force_qa, is_web, is_mobile, env_force)


func _rescale_metrics(viewport: Vector2, physical: Vector2) -> Dictionary:
	if ClassDB.class_exists("VvOrientationNotice"):
		return ClassDB.class_call_static("VvOrientationNotice", "rescale_metrics", viewport, physical)
	return _gd_rescale_metrics(viewport, physical)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_should_show(viewport: Vector2, force_qa: bool, is_web: bool, is_mobile: bool, env_force: bool) -> bool:
	var portrait := viewport.y > viewport.x
	var eligible := force_qa or is_web or is_mobile or env_force
	return portrait and eligible


func _gd_rescale_metrics(viewport: Vector2, physical: Vector2) -> Dictionary:
	if physical.x <= 0.0 or viewport.x <= 0.0:
		return {"valid": false}
	var density := physical.x / viewport.x
	var factor := clampf(1.0 / maxf(density, 0.01), 0.5, 4.0)
	return {
		"valid": true,
		"title_size": maxi(10, int(round(18.0 * factor))),
		"hint_size": maxi(9, int(round(13.0 * factor))),
		"panel_width": roundf(300.0 * factor),
	}
