class_name VfTheme
extends RefCounted
## Vector Flow design tokens and shared theme.
## Palette mirrors the web Vector Flow scene: navy field, teal active data,
## ivory text, gold for rewards/structure, muted blue-grey for metadata.

const NAVY := Color("#081725")
const SURFACE := Color("#10283b")
const SURFACE_DEEP := Color("#0b1d2c")
const TEAL := Color("#37cdbc")
const IVORY := Color("#f1e9d8")
const GOLD := Color("#d8b478")
const MUTED := Color("#9cb6b8")
const DANGER := Color("#e75c45")

## Per-member accents are the same values the web manifest uses.
const ALLY_ACCENTS: Array[Color] = [
	Color("#e75c45"),
	Color("#8f7fd4"),
	Color("#d0b473"),
	Color("#80af8d"),
]

const BORDER_SOFT := Color("#d8b47826")
const BORDER_GOLD := Color("#d8b47855")
const TEAL_WASH := Color("#37cdbc24")
const GOLD_WASH := Color("#d8b4781a")


static func accent_for(index: int) -> Color:
	return ALLY_ACCENTS[clampi(index, 0, ALLY_ACCENTS.size() - 1)]


## The project stretches a 1280x720 base with canvas_items/expand. On small
## windows that shrinks the whole UI; for the UI phase we keep 1 logical pixel
## per physical pixel whenever the window is phone-sized, so the 844x390 and
## 390x844 layouts are real layouts instead of a scaled-down desktop one.
static func responsive_scale_factor() -> float:
	var window := DisplayServer.window_get_size()
	if window.x <= 0 or window.y <= 0:
		return 1.0
	var natural := minf(float(window.x) / 1280.0, float(window.y) / 720.0)
	if natural <= 0.0:
		return 1.0
	if window.y < 560 or window.x < 720:
		return 1.0 / natural
	return 1.0


static func sync_window_scale(window: Window) -> void:
	if window == null:
		return
	var factor := responsive_scale_factor()
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	theme.set_color("font_color", "Label", IVORY)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)

	theme.set_stylebox("panel", "PanelContainer", panel_box())
	theme.set_stylebox("normal", "Button", button_box(Color("#0d2233"), BORDER_SOFT))
	theme.set_stylebox("hover", "Button", button_box(Color("#123047"), BORDER_GOLD))
	theme.set_stylebox("pressed", "Button", button_box(TEAL_WASH, TEAL))
	theme.set_stylebox("disabled", "Button", button_box(Color("#0a1a27"), Color("#d8b4781a")))
	theme.set_stylebox("focus", "Button", focus_box())
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", TEAL)
	theme.set_color("font_disabled_color", "Button", Color("#5d7178"))
	theme.set_constant("outline_size", "Button", 0)

	theme.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "PopupPanel", panel_box())
	return theme


static func panel_box(fill: Color = Color("#0c2133e6")) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = BORDER_SOFT
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 14
	box.content_margin_bottom = 14
	return box


static func button_box(fill: Color, border: Color, left_accent: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	if left_accent.a > 0.0:
		box.border_width_left = 3
		box.border_color = border
	box.set_corner_radius_all(2)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	if left_accent.a > 0.0:
		box.bg_color = fill
	return box


static func focus_box(color: Color = TEAL) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color.TRANSPARENT
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(2)
	box.draw_center = false
	return box


static func rule(color: Color = BORDER_SOFT, height: int = 1) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, height)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


## Diagonal crystal shard; used decoratively behind hub/title content.
static func shard(points: PackedVector2Array, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	poly.antialiased = true
	return poly
