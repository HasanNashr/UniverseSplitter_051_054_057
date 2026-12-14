extends SceneTree
## Bake the code-built Vector Flow theme into an editable Theme resource.
##
## The .tres is then the authoring surface (edit colors, fonts and styleboxes in
## the Inspector); VfTheme.load_theme() reads it and only falls back to
## build_theme() when it is missing. The drift guard in tests/ui/run_tests.gd
## compares the saved resource against the code theme.
##
## Run from the repo root:
##   godot --headless --path . -s tools/bake_ui_theme.gd
##   godot --headless --path . -s tools/bake_ui_theme.gd -- --force
##
## Without --force an existing Theme resource is skipped so generation never
## overwrites human edits.
##
## Port ke Rust (gdext): aturan timpa dihitung VvBakeUiTheme bila ekstensi
## dimuat; jika tidak, jatuh ke implementasi GDScript asli (_gd_).

const VfTheme = preload("res://scripts/ui/vf_theme.gd")


func _init() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	if not _should_bake(FileAccess.file_exists(VfTheme.THEME_PATH), force):
		print("SKIP %s: sudah ada (pakai --force untuk menimpa)" % VfTheme.THEME_PATH)
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	var theme := VfTheme.build_theme()
	var err := ResourceSaver.save(theme, VfTheme.THEME_PATH)
	if err != OK:
		push_error("Gagal menyimpan Theme: %s (error %d)" % [VfTheme.THEME_PATH, err])
		quit(1)
		return
	print("UI THEME BAKE: %s tersimpan" % VfTheme.THEME_PATH)
	quit(0)


func _should_bake(exists: bool, force: bool) -> bool:
	if ClassDB.class_exists("VvBakeUiTheme"):
		return ClassDB.class_call_static("VvBakeUiTheme", "should_bake", exists, force)
	return _gd_should_bake(exists, force)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_should_bake(exists: bool, force: bool) -> bool:
	return force or not exists
