extends Node2D
## Phase 11 HD-2D visual kit showcase + performance harness.
##
## Run native:   godot --path . res://scenes/vfx/VfxShowcase.tscn
## Benchmark:    godot --path . res://scenes/vfx/VfxShowcase.tscn -- --bench --tier=high
## Keys: V toggle VFX, R reduced motion, T cycle atmosphere region.
##
## The showcase is a standalone scene: it pulls no gameplay scripts and can be
## exported on its own to QA the visual package without touching the game.

const IVORY := Color("#f1e9d8")
const MUTED := Color("#9cb6b8")
const GOLD := Color("#d8b478")
const TEAL := Color("#37cdbc")
const NAVY := Color("#081725")

const MENU_ROWS := [
	{"icon": "res://assets/env/icons/ui-crystal.svg", "label": "Jelajah", "hint": "field"},
	{"icon": "res://assets/env/icons/status-boost.svg", "label": "Pertarungan", "hint": "combat"},
	{"icon": "res://assets/env/icons/status-guard.svg", "label": "Sistem", "hint": "menu"},
]

const REGION_CYCLE := ["forest", "village", "cave", "tower", "coast", "default"]

var tier := VfxTier.Tier.MEDIUM
var reduced_motion := false

var _vp := Vector2(1280, 720)
var _world_rect := Rect2()
var _ui_rect := Rect2()
var _time := 0.0
var _vfx_enabled := true
var _region_index := 0

var _world: ShowcaseWorld
var _shadows: Node2D
var _actor: Node2D
var _shadow: ContactShadow
var _water: WaterVfx
var _crystal: CrystalLight
var _particles: AmbientParticles
var _atmosphere: Atmosphere

var _ui_layer: CanvasLayer
var _ui_root: Control
var _ui_column: VBoxContainer
var _kicker: Label
var _title_label: Label
var _subtitle: Label
var _tier_label: Label
var _footer: Label
var _menu_panel: PanelContainer
var _menu_frame: MenuPolish
var _menu_rows: Array[Control] = []
var _env_panel: PanelContainer
var _env_rows: Dictionary = {}
var _ui_panel: PanelContainer
var _combat_panel: PanelContainer
var _combat_stage: Control
var _combat: CombatPolish
var _mobile: MobilePolish

var _vfx_nodes: Array[Node] = []
var _hit_timer := 0.8
var _demo_index := 0

var _bench := false
var _bench_phase := 0
var _bench_clock := 0.0
var _bench_frame := {"vfx": [], "plain": []}
var _bench_cpu := {"vfx": [], "plain": []}

var _shot_dir := ""
var _shot_size := Vector2i.ZERO
var _shot_frames := 45
var _shot_saved := false


func _ready() -> void:
	_vp = get_viewport_rect().size
	get_viewport().size_changed.connect(_relayout)
	_parse_args()
	if _shot_size != Vector2i.ZERO:
		get_window().size = _shot_size
	_build_world()
	_build_atmosphere()
	_build_ui()
	_apply_settings()
	_relayout()
	if _bench:
		Engine.max_fps = 0
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if not _shot_dir.is_empty():
		_take_shot_later()
	set_process(true)


func _parse_args() -> void:
	var parsed := _parse_args_plan(OS.get_cmdline_user_args())
	tier = int(parsed["tier"])
	_shot_dir = String(parsed["shot_dir"])
	_shot_size = parsed["shot_size"]
	_shot_frames = int(parsed["shot_frames"])
	reduced_motion = bool(parsed["reduced_motion"])
	_bench = bool(parsed["bench"])


func _parse_args_plan(args: PackedStringArray) -> Dictionary:
	if ClassDB.class_exists("VvShowcase"):
		var plain: Array = []
		for arg in args:
			plain.append(arg)
		return ClassDB.class_call_static("VvShowcase", "parse_args", plain, VfxTier.current_tier())
	return _gd_parse_args(args)


func _build_world() -> void:
	_world = ShowcaseWorld.new()
	_world.name = "ShowcaseWorld"
	_world.z_index = -10
	add_child(_world)

	_shadows = Node2D.new()
	_shadows.name = "ContactShadows"
	_shadows.z_index = -2
	add_child(_shadows)
	_vfx_nodes.append(_shadows)

	_actor = Node2D.new()
	_actor.name = "ActorAnchor"
	add_child(_actor)
	_shadow = ContactShadow.new()
	_shadow.name = "ActorShadow"
	_shadows.add_child(_shadow)
	_shadow.track(_actor)

	_water = WaterVfx.new()
	_water.name = "Water"
	_water.z_index = -1
	add_child(_water)
	_vfx_nodes.append(_water)

	_crystal = CrystalLight.new()
	_crystal.name = "CrystalLight"
	_crystal.z_index = 1
	add_child(_crystal)
	_vfx_nodes.append(_crystal)

	_particles = AmbientParticles.new()
	_particles.name = "AmbientParticles"
	_particles.z_index = 2
	add_child(_particles)
	_vfx_nodes.append(_particles)


func _build_atmosphere() -> void:
	_atmosphere = Atmosphere.new()
	_atmosphere.name = "Atmosphere"
	_atmosphere.region = REGION_CYCLE[_region_index]
	add_child(_atmosphere)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	_ui_layer.layer = 2
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_root)

	_ui_column = VBoxContainer.new()
	_ui_column.name = "UIColumn"
	_ui_column.add_theme_constant_override("separation", 8)
	_ui_root.add_child(_ui_column)

	_kicker = _label("VECTOR VALLEY  ·  HD-2D", 12, GOLD)
	_ui_column.add_child(_kicker)
	_title_label = _label("Phase 11 Visual Kit", 30, IVORY)
	_ui_column.add_child(_title_label)
	_subtitle = _label("Layered environment, particles and UI polish", 13, MUTED)
	_ui_column.add_child(_subtitle)

	var chip_row := HBoxContainer.new()
	chip_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tier_label = _label("TIER · MEDIUM", 12, TEAL)
	var chip := StyleBoxFlat.new()
	chip.bg_color = Color(0.22, 0.80, 0.74, 0.10)
	chip.border_color = Color(0.22, 0.80, 0.74, 0.35)
	chip.set_border_width_all(1)
	chip.set_corner_radius_all(3)
	chip.content_margin_left = 8
	chip.content_margin_right = 8
	chip.content_margin_top = 3
	chip.content_margin_bottom = 3
	_tier_label.add_theme_stylebox_override("normal", chip)
	chip_row.add_child(_tier_label)
	_ui_column.add_child(chip_row)

	_menu_panel = PanelContainer.new()
	_menu_panel.add_theme_stylebox_override("panel", _panel_box())
	_ui_column.add_child(_menu_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_menu_panel.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	margin.add_child(rows)
	for i in MENU_ROWS.size():
		var spec: Dictionary = MENU_ROWS[i]
		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(0, 30)
		row_panel.add_theme_stylebox_override("panel", _row_box(i == 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_panel.add_child(row)
		var icon := TextureRect.new()
		var texture := load(String(spec["icon"])) as Texture2D
		icon.texture = texture
		icon.custom_minimum_size = Vector2(16, 16)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var label := _label(String(spec["label"]), 15, IVORY)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		row.add_child(_label(String(spec["hint"]), 12, Color("#b9cccd")))
		var pad := Control.new()
		pad.custom_minimum_size = Vector2(4, 0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pad)
		rows.add_child(row_panel)
		_menu_rows.append(row_panel)

	_menu_frame = MenuPolish.new()
	_menu_frame.name = "MenuFrame"
	_ui_root.add_child(_menu_frame)
	_menu_frame.bind(_menu_rows[0])

	_env_panel = PanelContainer.new()
	_env_panel.add_theme_stylebox_override("panel", _panel_box())
	_ui_column.add_child(_env_panel)
	var em := MarginContainer.new()
	em.add_theme_constant_override("margin_left", 12)
	em.add_theme_constant_override("margin_right", 12)
	em.add_theme_constant_override("margin_top", 10)
	em.add_theme_constant_override("margin_bottom", 10)
	_env_panel.add_child(em)
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 5)
	em.add_child(ev)
	ev.add_child(_label("ENVIRONMENT LAYERS", 12, GOLD))
	for key in ["Water shader", "Contact shadows", "Crystal lights", "Ambient particles"]:
		var row := HBoxContainer.new()
		var name_label := _label(key, 12, MUTED)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var value := _label("-", 12, TEAL)
		row.add_child(value)
		ev.add_child(row)
		_env_rows[key] = value

	_ui_panel = PanelContainer.new()
	_ui_panel.add_theme_stylebox_override("panel", _panel_box())
	_ui_column.add_child(_ui_panel)
	var um := MarginContainer.new()
	um.add_theme_constant_override("margin_left", 12)
	um.add_theme_constant_override("margin_right", 12)
	um.add_theme_constant_override("margin_top", 10)
	um.add_theme_constant_override("margin_bottom", 10)
	_ui_panel.add_child(um)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 5)
	um.add_child(uv)
	uv.add_child(_label("UI POLISH", 12, GOLD))
	for pair in [["Menu frame", "facet"], ["Combat feedback", "live"],
			["Mobile controls", "compact"], ["Element icons", "11 svg"]]:
		var row := HBoxContainer.new()
		var name_label := _label(String(pair[0]), 12, MUTED)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(_label(String(pair[1]), 12, TEAL))
		uv.add_child(row)

	_combat_panel = PanelContainer.new()
	_combat_panel.add_theme_stylebox_override("panel", _panel_box())
	_ui_column.add_child(_combat_panel)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 10)
	cm.add_theme_constant_override("margin_right", 10)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	_combat_panel.add_child(cm)
	var cv := VBoxContainer.new()
	cm.add_child(cv)
	var head := HBoxContainer.new()
	head.add_child(_label("COMBAT FEEDBACK", 12, GOLD))
	var head_gap := Control.new()
	head_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_gap)
	head.add_child(_label("damage · weak · break", 11, Color("#a9bfc0")))
	cv.add_child(head)
	_combat_stage = Control.new()
	_combat_stage.custom_minimum_size = Vector2(0, 72)
	_combat_stage.clip_contents = true
	_combat_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_combat_stage)
	_combat = CombatPolish.new()
	_combat.name = "CombatPolish"
	_combat_stage.add_child(_combat)

	_mobile = MobilePolish.new()
	_mobile.name = "MobileControls"
	_ui_root.add_child(_mobile)
	_mobile.visible = false

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_column.add_child(spacer)
	_footer = _label("V toggle VFX · R reduced motion · T region", 11, Color("#a9bfc0"))
	_ui_column.add_child(_footer)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _panel_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.047, 0.125, 0.176, 0.92)
	box.border_color = Color(0.85, 0.70, 0.45, 0.22)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	return box


func _row_box(selected: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	if selected:
		box.bg_color = Color(0.22, 0.80, 0.74, 0.10)
		box.border_color = Color(0.22, 0.80, 0.74, 0.45)
		box.border_width_left = 2
	box.set_corner_radius_all(3)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box


func _apply_settings() -> void:
	_water.reduced_motion = reduced_motion
	_crystal.reduced_motion = reduced_motion
	_particles.reduced_motion = reduced_motion
	_atmosphere.reduced_motion = reduced_motion
	_menu_frame.reduced_motion = reduced_motion
	_combat.reduced_motion = reduced_motion
	_water.tier = tier
	_atmosphere.tier = tier
	_particles.tier = tier
	_update_chip()


func _update_chip() -> void:
	if _tier_label == null:
		return
	_tier_label.text = _chip_text(VfxTier.tier_name(tier), reduced_motion)


func _chip_text(tier_name: String, p_reduced_motion: bool) -> String:
	if ClassDB.class_exists("VvShowcase"):
		return ClassDB.class_call_static("VvShowcase", "chip_text", tier_name, p_reduced_motion)
	return _gd_chip_text(tier_name, p_reduced_motion)


func _relayout() -> void:
	# The window can resize during _ready before the showcase is built.
	if _world == null or _ui_column == null:
		return
	if _sync_content_scale():
		_relayout.call_deferred()
		return
	_vp = get_viewport_rect().size
	var state := _layout_state(_vp)
	var compact := bool(state["compact"])
	_world_rect = state["world_rect"]
	_ui_rect = state["ui_rect"]

	_world.setup(_world_rect)
	_water.configure(Vector2i(_world.pond_rect.size), tier)
	_water.position = _world.position + _world.pond_rect.position
	_crystal.position = _world.position + _world.crystal_pos
	_crystal.radius = clampf(_world_rect.size.x * 0.09, 22.0, 64.0)
	_shadow.radius = clampf(_world_rect.size.y * 0.032, 10.0, 18.0)
	_shadow.set_strength(1.0)
	_particles.configure("mixed",
		Rect2(_world_rect.position + Vector2(8, 8), _world_rect.size - Vector2(16, 16)),
		tier)

	_ui_column.position = _ui_rect.position
	_ui_column.size = _ui_rect.size
	_ui_column.add_theme_constant_override("separation", int(state["separation"]))
	_title_label.add_theme_font_size_override("font_size", int(state["title_font"]))
	_subtitle.add_theme_font_size_override("font_size", int(state["subtitle_font"]))
	_footer.add_theme_font_size_override("font_size", int(state["footer_font"]))
	_footer.text = String(state["footer_text"])
	_combat_stage.custom_minimum_size = Vector2(0, int(state["combat_stage_height"]))

	_mobile.visible = compact
	if compact:
		_mobile.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_mobile.position = _world_rect.position
		_mobile.size = _world_rect.size
	_env_panel.visible = not compact
	if not compact:
		(_env_rows["Water shader"] as Label).text = "1 quad"
		(_env_rows["Contact shadows"] as Label).text = str(_shadows.get_child_count())
		(_env_rows["Crystal lights"] as Label).text = "1"
		var total := _particles.particle_total()
		(_env_rows["Ambient particles"] as Label).text = "%d / %d" % [
			total, int(VfxTier.budget(tier)["ambient_particles"])]
	_ui_panel.visible = not compact
	_hit_timer = 0.0
	queue_redraw()


## Keeps 1 logical pixel per physical pixel on phone-sized windows so the
## 390x844 and 844x390 layouts are real layouts, mirroring VfTheme's approach
## without depending on the UI scripts. Returns true when the factor changed.
func _sync_content_scale() -> bool:
	var window := get_window()
	if window == null:
		return false
	var plan := _content_scale_plan(Vector2(DisplayServer.window_get_size()),
		window.content_scale_factor)
	if not bool(plan["changed"]):
		return false
	window.content_scale_factor = float(plan["factor"])
	return true


func _content_scale_plan(window_size: Vector2, current: float) -> Dictionary:
	if ClassDB.class_exists("VvShowcase"):
		return ClassDB.class_call_static("VvShowcase", "content_scale_plan", window_size, current)
	return _gd_content_scale_plan(window_size, current)


func _take_shot_later() -> void:
	for i in _shot_frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if _shot_saved:
		return
	_shot_saved = true
	var image := get_viewport().get_texture().get_image()
	var size := image.get_size()
	var path := _shot_dir.path_join("vfx_showcase_%dx%d.png" % [size.x, size.y])
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	var error := image.save_png(path)
	print("VFX_SHOT ", path, " ", image.get_size(), " err=", error)
	get_tree().quit()


func _process(delta: float) -> void:
	_time += delta
	if _world != null:
		_actor.position = _world.position + _world.actor_pos
	_hit_timer -= delta
	if _hit_timer <= 0.0:
		_hit_timer = 0.9
		_demo_hit()
	if _bench:
		_run_bench(delta)
	queue_redraw()


## The actor is drawn by the showcase root (z 0) so it stays above the water
## quad (z -1) and shadow (z -2) while the landscape sits at z -10.
func _draw() -> void:
	if _world == null:
		return
	var p := _world.position + _world.actor_pos + Vector2(0, sin(_world.time * 6.0))
	var s := clampf(_world_rect.size.x / 420.0, 1.0, 2.2)
	draw_circle(p + Vector2(0, -4) * s, 9.0 * s, Color(0.35, 0.85, 0.75, 0.08))
	draw_set_transform(p, 0.0, Vector2(s, s))
	# Legs
	draw_rect(Rect2(-3, 2, 2, 4), Color("#2a2a33"))
	draw_rect(Rect2(1, 2, 2, 4), Color("#2a2a33"))
	# Body and cape
	draw_rect(Rect2(-4, -6, 8, 9), Color("#2f8f86"))
	var cape := PackedVector2Array([
		Vector2(-4, -5), Vector2(-7 + sin(_world.time * 3.0), 4), Vector2(-2, 3),
	])
	draw_colored_polygon(cape, Color("#e75c45"))
	# Rim light from the crystal side (upper left).
	draw_line(Vector2(-4, -6), Vector2(-4, 2), Color(0.55, 0.95, 0.88, 0.8), 1.0)
	# Head, hair, eyes
	draw_circle(Vector2(0, -10), 3.6, Color("#f1e4cf"))
	draw_rect(Rect2(-3.4, -13.4, 6.8, 2.6), Color("#d8b478"))
	draw_rect(Rect2(-1.6, -10.6, 1.0, 1.0), Color("#1a2028"))
	draw_rect(Rect2(0.6, -10.6, 1.0, 1.0), Color("#1a2028"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _demo_hit() -> void:
	if _combat_stage == null or _combat == null:
		return
	var plan := _demo_hit_plan(_demo_index, _combat_stage.size.x)
	# Always show a damage number, plus one rotating flavour effect, so the
	# feedback card never reads as an empty placeholder in a screenshot.
	_combat.hit_at(plan["pos"], int(plan["damage"]))
	var effect := String(plan["effect"])
	if effect == "weakness":
		_combat.weakness_at(plan["effect_pos"], String(plan["element"]))
	elif effect == "break":
		_combat.break_at(plan["effect_pos"])
	_demo_index += 1


func _demo_hit_plan(index: int, stage_width: float) -> Dictionary:
	if ClassDB.class_exists("VvShowcase"):
		return ClassDB.class_call_static("VvShowcase", "demo_hit_plan", index, stage_width)
	return _gd_demo_hit_plan(index, stage_width)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_V:
			_set_vfx_enabled(not _vfx_enabled)
		KEY_R:
			reduced_motion = not reduced_motion
			_apply_settings()
		KEY_T:
			_region_index = (_region_index + 1) % REGION_CYCLE.size()
			_atmosphere.set_region(REGION_CYCLE[_region_index])


func _set_vfx_enabled(value: bool) -> void:
	_vfx_enabled = value
	for node in _vfx_nodes:
		if is_instance_valid(node):
			(node as CanvasItem).visible = value
	_atmosphere.visible = value
	_update_chip()


# --- Benchmark ----------------------------------------------------------

func _run_bench(delta: float) -> void:
	_bench_clock += delta
	var key := "vfx" if _bench_phase == 0 else "plain"
	if _bench_clock > 0.75:
		_bench_frame[key].append(delta * 1000.0)
		var cpu_ms := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
		_bench_cpu[key].append(cpu_ms)
	if _bench_clock >= 5.0:
		_bench_clock = 0.0
		_bench_phase += 1
		if _bench_phase == 1:
			_set_vfx_enabled(false)
		elif _bench_phase == 2:
			_report_bench()
			get_tree().quit()


func _report_bench() -> void:
	var lines: Array[String] = []
	for key in ["vfx", "plain"]:
		var frames: Array = _bench_frame[key]
		var cpu: Array = _bench_cpu[key]
		lines.append("%s frame avg=%.2fms p95=%.2fms cpu avg=%.2fms n=%d" % [
			key, _avg(frames), _p95(frames), _avg(cpu), frames.size()])
	var overhead := _avg(_bench_frame["vfx"]) - _avg(_bench_frame["plain"])
	lines.append("vfx frame overhead avg=%.2fms" % overhead)
	print("VFX_BENCH ", " | ".join(lines))


func _avg(values: Array) -> float:
	if ClassDB.class_exists("VvShowcase"):
		return float(ClassDB.class_call_static("VvShowcase", "avg", values))
	return _gd_avg(values)


func _p95(values: Array) -> float:
	if ClassDB.class_exists("VvShowcase"):
		return float(ClassDB.class_call_static("VvShowcase", "p95", values))
	return _gd_p95(values)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _layout_state(vp: Vector2) -> Dictionary:
	if ClassDB.class_exists("VvShowcase"):
		return ClassDB.class_call_static("VvShowcase", "layout_state", vp)
	return _gd_layout_state(vp)


func _gd_layout_state(vp: Vector2) -> Dictionary:
	var portrait := vp.y > vp.x
	var compact := vp.y < 560.0 or vp.x < 720.0
	var margin := 12.0 if compact else 24.0
	var top_margin := 32.0 if portrait else margin
	var bottom_margin := 28.0 if portrait else margin
	var world_rect: Rect2
	var ui_rect: Rect2
	if portrait:
		world_rect = Rect2(margin, top_margin, vp.x - margin * 2.0, vp.y * 0.46)
		ui_rect = Rect2(margin, world_rect.end.y + 10.0, vp.x - margin * 2.0,
			vp.y - world_rect.end.y - bottom_margin - top_margin)
	else:
		var world_w := vp.x * (0.55 if compact else 0.58)
		world_rect = Rect2(margin, margin, world_w - margin * 1.5,
			vp.y - margin * 2.0)
		ui_rect = Rect2(world_rect.end.x + margin * 0.5, margin,
			vp.x - world_rect.end.x - margin * 1.5, vp.y - margin * 2.0)
	return {
		"portrait": portrait,
		"compact": compact,
		"world_rect": world_rect,
		"ui_rect": ui_rect,
		"separation": 6 if compact else 8,
		"title_font": 24 if compact else 30,
		"subtitle_font": 12 if compact else 13,
		"footer_font": 10 if compact else 11,
		"footer_text": "sentuh · gerak / A / B / Z / P" if compact \
			else "V toggle VFX · R reduced motion · T region",
		"combat_stage_height": 56 if compact else 72,
	}


func _gd_parse_args(args: PackedStringArray) -> Dictionary:
	var out := {
		"tier": VfxTier.current_tier(),
		"shot_dir": "",
		"shot_size": Vector2i.ZERO,
		"shot_frames": 45,
		"reduced_motion": false,
		"bench": false,
	}
	for arg in args:
		if arg.begins_with("--tier="):
			out["tier"] = VfxTier.tier_from_string(arg.trim_prefix("--tier="))
		elif arg.begins_with("--shot="):
			out["shot_dir"] = arg.trim_prefix("--shot=")
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				out["shot_size"] = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--shot-frames="):
			out["shot_frames"] = maxi(int(arg.trim_prefix("--shot-frames=")), 1)
		elif arg == "--reduced-motion":
			out["reduced_motion"] = true
		elif arg == "--bench":
			out["bench"] = true
	return out


func _gd_content_scale_plan(window_size: Vector2, current: float) -> Dictionary:
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return {"factor": current, "changed": false}
	var natural := minf(window_size.x / 1280.0, window_size.y / 720.0)
	if natural <= 0.0:
		return {"factor": current, "changed": false}
	var factor := 1.0
	if window_size.y < 560.0 or window_size.x < 720.0:
		factor = 1.0 / natural
	if is_equal_approx(current, factor):
		return {"factor": current, "changed": false}
	return {"factor": factor, "changed": true}


func _gd_chip_text(tier_name: String, p_reduced_motion: bool) -> String:
	return "TIER · %s    MOTION · %s" % [
		tier_name.to_upper(),
		"REDUCED" if p_reduced_motion else "FULL",
	]


func _gd_avg(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += float(value)
	return total / float(values.size())


func _gd_p95(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	var index := clampi(int(float(sorted.size()) * 0.95), 0, sorted.size() - 1)
	return float(sorted[index])


func _gd_demo_hit_plan(index: int, stage_width: float) -> Dictionary:
	var width := maxf(stage_width - 120.0, 80.0)
	var pos := Vector2(44.0 + fmod(float(index * 47), width),
		32.0 + float(index % 2) * 14.0)
	var effect := ""
	var element := ""
	var effect_pos := pos
	if index % 2 == 1:
		effect = "weakness"
		element = ["fire", "ice", "thunder"][index % 3]
		effect_pos = pos + Vector2(36, 6)
	elif index % 3 == 2:
		effect = "break"
		effect_pos = pos + Vector2(-30, 8)
	return {
		"pos": pos,
		"damage": 37 + (index % 5) * 11,
		"effect": effect,
		"element": element,
		"effect_pos": effect_pos,
	}
