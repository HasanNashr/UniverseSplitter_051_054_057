extends SceneTree
## Build the dedicated Vector Flow V2 theme.
##
##   godot --headless --path . -s tools/build_vf_v2_theme.gd
##   godot --headless --path . -s tools/build_vf_v2_theme.gd -- --force
##
## Output: resources/ui/vector_flow_v2_theme.tres - a reusable Theme resource
## for the V2 presentation scenes. It only defines presentation defaults;
## layout lives in the scenes. Existing output is skipped without --force.
##
## Port ke Rust (gdext): spesifikasi StyleBoxFlat dihitung VvBuildVfV2Theme
## bila ekstensi dimuat; jika tidak, metode jatuh ke implementasi GDScript
## asli (_gd_). Theme dan penyimpanan resource tetap di sini.

const OUT_PATH := "res://resources/ui/vector_flow_v2_theme.tres"

const NAVY := Color("0a1520")
const NAVY_DEEP := Color("060d15")
const TEAL := Color("37cdbc")
const IVORY := Color("f1e9d8")
const GOLD := Color("d8b478")
const MUTED := Color("94a8ab")
const DANGER := Color("e06f5c")

var force := false


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--force":
			force = true
	if not force and ResourceLoader.exists(OUT_PATH):
		print("SKIP %s (sudah ada, pakai --force)" % OUT_PATH)
		quit(0)
		return
	var theme := Theme.new()
	theme.default_font_size = 16

	# Labels: ivory by default, muted secondary.
	theme.set_color("font_color", "Label", IVORY)
	theme.set_font_size("font_size", "Label", 16)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	theme.set_constant("shadow_offset_x", "Label", 1)
	theme.set_constant("shadow_offset_y", "Label", 1)

	# Buttons: flat by default, teal underline on hover, angular wedge on press.
	var button := _button_styles(TEAL, IVORY)
	var normal := _stylebox(button["normal"])
	var hover := _stylebox(button["hover"])
	var pressed := _stylebox(button["pressed"])
	var focus := _stylebox(button["focus"])
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_color("font_color", "Button", MUTED)
	theme.set_color("font_hover_color", "Button", IVORY)
	theme.set_color("font_pressed_color", "Button", IVORY)
	theme.set_color("font_focus_color", "Button", IVORY)
	theme.set_font_size("font_size", "Button", 20)

	# Panels: no cards, only a hairline when a page really needs a surface.
	theme.set_stylebox("panel", "PanelContainer", _stylebox(_panel_style(NAVY_DEEP, GOLD)))

	# Scroll bars: thin, quiet.
	theme.set_stylebox("scroll", "VScrollBar", _stylebox(_scroll_style(TEAL)))
	theme.set_stylebox("grabber", "VScrollBar", _stylebox(_grabber_style(TEAL)))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _stylebox(_grabber_style(IVORY)))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _stylebox(_grabber_style(IVORY)))

	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var err := ResourceSaver.save(theme, OUT_PATH)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [OUT_PATH, err])
		quit(1)
		return
	print("SAVED %s" % OUT_PATH)
	quit(0)


## --- Helper murni: Rust bila tersedia, fallback GDScript ---


func _grabber_style(color: Color) -> Dictionary:
	if ClassDB.class_exists("VvBuildVfV2Theme"):
		return ClassDB.class_call_static("VvBuildVfV2Theme", "grabber_style", color)
	return _gd_grabber_style(color)


func _scroll_style(color: Color) -> Dictionary:
	if ClassDB.class_exists("VvBuildVfV2Theme"):
		return ClassDB.class_call_static("VvBuildVfV2Theme", "scroll_style", color)
	return _gd_scroll_style(color)


func _button_styles(teal: Color, ivory: Color) -> Dictionary:
	if ClassDB.class_exists("VvBuildVfV2Theme"):
		return ClassDB.class_call_static("VvBuildVfV2Theme", "button_styles", teal, ivory)
	return _gd_button_styles(teal, ivory)


func _panel_style(deep: Color, gold: Color) -> Dictionary:
	if ClassDB.class_exists("VvBuildVfV2Theme"):
		return ClassDB.class_call_static("VvBuildVfV2Theme", "panel_style", deep, gold)
	return _gd_panel_style(deep, gold)


func _stylebox(spec: Dictionary) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	for key in spec:
		box.set(key, spec[key])
	return box


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_grabber_style(color: Color) -> Dictionary:
	return {
		"bg_color": Color(color, 0.7),
		"content_margin_left": 3,
		"content_margin_right": 3,
	}


func _gd_scroll_style(color: Color) -> Dictionary:
	return {
		"bg_color": Color(color, 0.25),
		"content_margin_left": 2,
		"content_margin_right": 2,
	}


func _gd_button_styles(teal: Color, ivory: Color) -> Dictionary:
	return {
		"normal": {"bg_color": Color(0, 0, 0, 0)},
		"hover": {
			"bg_color": Color(teal, 0.06),
			"border_width_left": 2,
			"border_color": Color(teal, 0.3),
		},
		"pressed": {"bg_color": Color(0, 0, 0, 0)},
		"focus": {
			"draw_center": false,
			"border_width_bottom": 2,
			"border_color": Color(ivory, 0.7),
		},
	}


func _gd_panel_style(deep: Color, gold: Color) -> Dictionary:
	return {
		"bg_color": Color(deep, 0.55),
		"border_width_top": 1,
		"border_color": Color(gold, 0.16),
	}
