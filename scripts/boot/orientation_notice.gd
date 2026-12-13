extends CanvasLayer
## Lightweight landscape-orientation notice for portrait viewports.
##
## Browser orientation locking is not universally available, so the game shows
## a visual hint instead of depending on it. The notice never pauses the tree,
## changes gameplay state, touches saves or blocks input - it is a hint layered
## above the scene, shown only in portrait on web/mobile (or when forced for
## QA). Portrait support itself is deferred; landscape is the supported target.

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
	var portrait := viewport.y > viewport.x
	var eligible := force_for_qa or OS.has_feature("web") or OS.has_feature("mobile") \
		or OS.get_environment("VV_FORCE_ORIENTATION_NOTICE") == "1"
	visible = portrait and eligible
	if visible:
		_rescale(viewport)


## The interface is authored for a 1280x720 logical viewport, so a portrait
## window can map to a very different logical size depending on the current
## content scale. Size the hint in physical pixels instead of trusting the
## logical font size: density = physical px per logical px.
func _rescale(viewport: Vector2) -> void:
	var physical := Vector2(get_window().size)
	if physical.x <= 0.0 or viewport.x <= 0.0:
		return
	var density := physical.x / viewport.x
	var factor := clampf(1.0 / maxf(density, 0.01), 0.5, 4.0)
	_title.add_theme_font_size_override("font_size", maxi(10, int(round(18.0 * factor))))
	_hint.add_theme_font_size_override("font_size", maxi(9, int(round(13.0 * factor))))
	_panel.custom_minimum_size.x = roundf(300.0 * factor)
