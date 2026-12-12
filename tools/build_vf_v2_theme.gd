extends SceneTree
## Build the dedicated Vector Flow V2 theme.
##
##   godot --headless --path . -s tools/build_vf_v2_theme.gd
##   godot --headless --path . -s tools/build_vf_v2_theme.gd -- --force
##
## Output: resources/ui/vector_flow_v2_theme.tres - a reusable Theme resource
## for the V2 presentation scenes. It only defines presentation defaults;
## layout lives in the scenes. Existing output is skipped without --force.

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
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(TEAL, 0.06)
	hover.border_width_left = 2
	hover.border_color = Color(TEAL, 0.3)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(0, 0, 0, 0)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_width_bottom = 2
	focus.border_color = Color(IVORY, 0.7)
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
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(NAVY_DEEP, 0.55)
	panel.border_width_top = 1
	panel.border_color = Color(GOLD, 0.16)
	theme.set_stylebox("panel", "PanelContainer", panel)

	# Scroll bars: thin, quiet.
	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(TEAL, 0.25)
	scroll.content_margin_left = 2
	scroll.content_margin_right = 2
	theme.set_stylebox("scroll", "VScrollBar", scroll)
	theme.set_stylebox("grabber", "VScrollBar", _grabber(TEAL))
	theme.set_stylebox("grabber_highlight", "VScrollBar", _grabber(IVORY))
	theme.set_stylebox("grabber_pressed", "VScrollBar", _grabber(IVORY))

	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var err := ResourceSaver.save(theme, OUT_PATH)
	if err != OK:
		push_error("Gagal menyimpan %s (err %d)" % [OUT_PATH, err])
		quit(1)
		return
	print("SAVED %s" % OUT_PATH)
	quit(0)


func _grabber(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.7)
	box.content_margin_left = 3
	box.content_margin_right = 3
	return box
