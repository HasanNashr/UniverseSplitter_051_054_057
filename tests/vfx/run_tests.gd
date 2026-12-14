extends Node
## Phase 11 VFX tests: shaders, tier budgets, procedural textures, scenes, and
## the integration hooks. Run headless through the project:
##   godot --headless --path . res://tests/vfx/VfxTestRunner.tscn
## The process exits with code 1 when any check fails.
##
## Port ke Rust (gdext): helper geometri murni (_rect_origin_ok, _rect_fits)
## dijalankan VvVfxRunTests bila ekstensi dimuat; runner, check/eq, dan nilai
## golden tetap di sini (itu oracle). Jika tidak, helper jatuh ke _gd_.

var checks := 0
var failures := 0


func _ready() -> void:
	print("== Vector Valley VFX tests ==")
	_test_shaders()
	_test_tiers()
	_test_textures()
	await frames(1)
	_test_scenes()
	await frames(1)
	_test_particles()
	_test_water()
	_test_shadows()
	_test_lights()
	_test_atmosphere()
	_test_menu_polish()
	_test_combat_polish()
	_test_mobile_polish()
	_test_icons()
	_test_kit_hooks()
	print("== %d checks, %d failures ==" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func check(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", name)


func eq(actual: Variant, expected: Variant, name: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		print("FAIL: %s (expected %s, got %s)" % [name, str(expected), str(actual)])


func _rect_origin_ok(rect: Rect2) -> bool:
	if ClassDB.class_exists("VvVfxRunTests"):
		return ClassDB.class_call_static("VvVfxRunTests", "rect_origin_ok", rect)
	return rect.position.x >= 0.0 and rect.position.y >= 0.0


func _rect_fits(rect: Rect2, viewport: Vector2) -> bool:
	if ClassDB.class_exists("VvVfxRunTests"):
		return ClassDB.class_call_static("VvVfxRunTests", "rect_fits", rect, viewport)
	return rect.end.x <= viewport.x and rect.end.y <= viewport.y


# --- Shaders ------------------------------------------------------------

func _uniform_names(shader: Shader) -> Array:
	var out: Array = []
	for entry in shader.get_shader_uniform_list():
		out.append(String(entry["name"]))
	return out


func _test_shaders() -> void:
	var required := {
		"res://assets/shaders/hd2d_water.gdshader": ["reduced_motion", "flow_speed", "foam_strength"],
		"res://assets/shaders/hd2d_contact_shadow.gdshader": ["shadow_color", "squash", "strength"],
		"res://assets/shaders/hd2d_crystal_light.gdshader": ["light_color", "flicker", "reduced_motion"],
		"res://assets/shaders/hd2d_atmosphere.gdshader": ["top_tint", "vignette_strength", "reduced_motion"],
		"res://assets/shaders/hd2d_ui_focus.gdshader": ["accent", "focus", "reduced_motion"],
		"res://assets/shaders/hd2d_combat_flash.gdshader": ["flash_color", "progress", "rays"],
	}
	for path in required.keys():
		check(ResourceLoader.exists(path), "shader exists " + path)
		var shader := load(path) as Shader
		check(shader != null, "shader loads " + path)
		if shader == null:
			continue
		var names := _uniform_names(shader)
		for wanted in required[path]:
			check(names.has(wanted), "%s has uniform %s" % [path.get_file(), wanted])
		# Web budget: no back-buffer screen reads in any VFX shader.
		check(not shader.code.contains("SCREEN_TEXTURE"), "no screen texture " + path.get_file())


# --- Tiers --------------------------------------------------------------

func _test_tiers() -> void:
	eq(int(VfxTier.budget(VfxTier.Tier.LOW)["ambient_particles"]), 12, "low ambient budget")
	eq(int(VfxTier.budget(VfxTier.Tier.MEDIUM)["ambient_particles"]), 24, "medium ambient budget")
	eq(int(VfxTier.budget(VfxTier.Tier.HIGH)["ambient_particles"]), 36, "high ambient budget")
	eq(int(VfxTier.budget(VfxTier.Tier.LOW)["point_lights"]), 0, "low has no point lights")
	check(int(VfxTier.budget(VfxTier.Tier.MEDIUM)["point_lights"]) >= 1, "medium allows a point light")

	var mixed_low := VfxTier.particle_count("dust", 0) + VfxTier.particle_count("leaves", 0) \
		+ VfxTier.particle_count("fireflies", 0)
	eq(mixed_low, 12, "mixed low sums to budget")
	var mixed_high := VfxTier.particle_count("dust", 2) + VfxTier.particle_count("leaves", 2) \
		+ VfxTier.particle_count("fireflies", 2)
	eq(mixed_high, 36, "mixed high sums to budget")
	eq(VfxTier.particle_count("unknown", 1), 0, "unknown preset is empty")

	check(VfxTier.estimated_draw_calls(0) < VfxTier.estimated_draw_calls(2), "draw calls grow with tier")
	eq(VfxTier.tier_name(1), "medium", "tier name")
	eq(VfxTier.tier_from_string("high"), VfxTier.Tier.HIGH, "tier from string")
	eq(VfxTier.tier_from_string("garbage"), VfxTier.Tier.MEDIUM, "tier fallback")

	var copy := VfxTier.budget(VfxTier.Tier.LOW)
	copy["ambient_particles"] = 999
	eq(int(VfxTier.budget(VfxTier.Tier.LOW)["ambient_particles"]), 12, "budget returns a copy")


# --- Textures -----------------------------------------------------------

func _test_textures() -> void:
	VfxTextures.clear_cache()
	var dust := VfxTextures.dust()
	check(dust != null and dust.get_width() == 3, "dust texture 3px")
	check(dust == VfxTextures.dust(), "dust texture cached")
	var firefly := VfxTextures.firefly()
	eq(firefly.get_width(), 8, "firefly texture 8px")
	var leaf := VfxTextures.leaf()
	eq(leaf.get_width(), 5, "leaf texture 5px")
	var water := VfxTextures.water_tile()
	eq(water.get_size(), Vector2(32, 24), "water tile is 32x24")
	var facet := VfxTextures.crystal_facet()
	eq(facet.get_width(), 24, "crystal facet 24px")
	VfxTextures.clear_cache()
	check(VfxTextures.dust() != dust, "clear_cache regenerates")


# --- Scenes -------------------------------------------------------------

func _test_scenes() -> void:
	var scenes := {
		"res://scenes/vfx/WaterLayer.tscn": "WaterSurface",
		"res://scenes/vfx/ContactShadow.tscn": "ShadowQuad",
		"res://scenes/vfx/CrystalLight.tscn": "GlowQuad",
		"res://scenes/vfx/Atmosphere.tscn": "AtmosphereQuad",
		"res://scenes/vfx/ui/MenuPolish.tscn": "FacetFrame",
		"res://scenes/vfx/ui/MobilePolish.tscn": "Touch_interact",
	}
	for path in scenes.keys():
		var packed := load(path) as PackedScene
		check(packed != null, "scene loads " + path)
		if packed == null:
			continue
		var node := packed.instantiate()
		add_child(node)
		await frames(1)
		check(node.is_inside_tree(), "scene enters tree " + path)
		check(node.get_node_or_null(String(scenes[path])) != null,
			"%s builds %s" % [path.get_file(), scenes[path]])
		node.queue_free()
		await frames(1)

	var particles_scene := load("res://scenes/vfx/AmbientParticles.tscn") as PackedScene
	var particles := particles_scene.instantiate() as AmbientParticles
	add_child(particles)
	await frames(1)
	check(particles.layer_count() > 0, "particle scene builds layers")
	particles.queue_free()

	var combat_scene := load("res://scenes/vfx/ui/CombatPolish.tscn") as PackedScene
	var combat := combat_scene.instantiate() as CombatPolish
	add_child(combat)
	combat.hit_at(Vector2(10, 10), 5)
	check(combat.effect_count() > 0, "combat scene spawns effects")
	combat.queue_free()
	await frames(1)


# --- Particles ----------------------------------------------------------

func _test_particles() -> void:
	var particles := AmbientParticles.new()
	add_child(particles)
	particles.configure("mixed", Rect2(0, 0, 240, 160), VfxTier.Tier.LOW)
	eq(particles.layer_count(), 3, "mixed has three layers")
	eq(particles.particle_total(), 12, "mixed low total")
	particles.tier = VfxTier.Tier.HIGH
	await frames(1)
	eq(particles.particle_total(), 36, "mixed high total")
	particles.reduced_motion = true
	for child in particles.get_children():
		if child is CPUParticles2D and not child.is_queued_for_deletion():
			check(not child.emitting, "reduced motion stops " + child.name)
	particles.reduced_motion = false
	for child in particles.get_children():
		if child is CPUParticles2D and not child.is_queued_for_deletion():
			check(child.emitting, "particles resume " + child.name)
	particles.configure("fireflies", Rect2(0, 0, 100, 100), VfxTier.Tier.MEDIUM)
	await frames(1)
	eq(particles.layer_count(), 1, "fireflies has one layer")
	eq(particles.particle_total(), 6, "fireflies medium count")
	particles.queue_free()
	await frames(1)


# --- Water --------------------------------------------------------------

func _test_water() -> void:
	var water := WaterVfx.new()
	add_child(water)
	water.configure(Vector2i(96, 64), VfxTier.Tier.MEDIUM)
	await frames(1)
	eq(water.patch_size, Vector2i(96, 64), "water patch size")
	var sprite := water.get_node_or_null("WaterSurface") as Sprite2D
	check(sprite != null, "water sprite exists")
	if sprite != null:
		eq(sprite.region_rect.size, Vector2(96, 64), "water region matches")
		check(sprite.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "water repeats")
	check(water.water_material != null, "water material exists")
	if water.water_material != null:
		eq(water.water_material.get_shader_parameter("wobble_pixels"), 0.35, "medium wobble")
		eq(water.water_material.get_shader_parameter("ellipse_mask"), true, "patch clips to ellipse")
		water.tier = VfxTier.Tier.LOW
		eq(water.water_material.get_shader_parameter("wobble_pixels"), 0.0, "low disables wobble")
		eq(water.water_material.get_shader_parameter("caustic_strength"), 0.175, "low halves caustics")
		water.reduced_motion = true
		eq(water.water_material.get_shader_parameter("reduced_motion"), true, "water reduced motion")
	water.queue_free()


# --- Shadows ------------------------------------------------------------

func _test_shadows() -> void:
	var actor := Node2D.new()
	actor.position = Vector2(40, 30)
	add_child(actor)
	var shadow := ContactShadow.new()
	add_child(shadow)
	shadow.track(actor)
	eq(shadow.global_position, Vector2(40, 32), "shadow tracks actor")
	actor.position = Vector2(70, 55)
	shadow._process(0.016)
	eq(shadow.global_position, Vector2(70, 57), "shadow follows movement")
	shadow.radius = 12.0
	var quad := shadow.get_node_or_null("ShadowQuad") as ColorRect
	check(quad != null, "shadow quad exists")
	if quad != null:
		eq(quad.size, Vector2(24, 24), "shadow quad resizes")
	shadow.set_strength(0.25)
	eq(shadow.strength, 0.25, "shadow strength clamps")
	shadow.untrack()
	actor.position = Vector2(0, 0)
	shadow._process(0.016)
	eq(shadow.global_position, Vector2(70, 57), "untracked shadow stays")
	shadow.queue_free()
	actor.queue_free()


# --- Lights -------------------------------------------------------------

func _test_lights() -> void:
	var host := Node2D.new()
	add_child(host)
	var light := CrystalLight.new()
	host.add_child(light)
	light.radius = 40.0
	await frames(1)
	eq(light.radius, 40.0, "light radius")
	var quad := light.get_node_or_null("GlowQuad") as ColorRect
	check(quad != null, "glow quad exists")
	if quad != null:
		eq(quad.size, Vector2(80, 80), "glow quad covers radius")
	check(light.get_node_or_null("PointLight") == null, "no point light by default")

	var lit := CrystalLight.new()
	lit.enable_point_light = true
	host.add_child(lit)
	await frames(1)
	check(lit.get_node_or_null("PointLight") != null, "optional point light")
	lit.queue_free()
	light.queue_free()
	host.queue_free()


# --- Atmosphere ---------------------------------------------------------

func _test_atmosphere() -> void:
	var atmosphere := Atmosphere.new()
	add_child(atmosphere)
	eq(atmosphere.region, "village", "default region")
	var mat := atmosphere.material()
	check(mat != null, "atmosphere material")
	if mat != null:
		eq(mat.get_shader_parameter("tint_strength"), 0.12, "village tint")
		atmosphere.set_region("cave")
		eq(mat.get_shader_parameter("tint_strength"), 0.22, "cave tint")
		atmosphere.tier = VfxTier.Tier.LOW
		check(float(mat.get_shader_parameter("vignette_strength")) < 0.45, "low trims vignette")
		atmosphere.reduced_motion = true
		eq(mat.get_shader_parameter("reduced_motion"), true, "atmosphere reduced motion")
	eq(Atmosphere.region_names().size(), 6, "six region presets")
	var quad := atmosphere.get_child(0) as ColorRect
	check(quad != null and quad.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"atmosphere ignores mouse")
	atmosphere.queue_free()


# --- Menu polish --------------------------------------------------------

func _test_menu_polish() -> void:
	var host := Control.new()
	host.size = Vector2(400, 300)
	add_child(host)
	var target := Control.new()
	target.position = Vector2(20, 30)
	target.size = Vector2(120, 40)
	host.add_child(target)
	var frame := MenuPolish.new()
	host.add_child(frame)
	frame.bind(target)
	frame._sync()
	eq(frame.position, Vector2(20, 30) - Vector2(frame.frame_margin, frame.frame_margin),
		"menu frame follows target x")
	eq(frame.size, Vector2(120, 40) + Vector2(frame.frame_margin, frame.frame_margin) * 2.0,
		"menu frame follows target size")
	frame.set_focused(false)
	eq(frame.focused, false, "menu focus off")
	eq(frame._material.get_shader_parameter("focus"), 0.35, "menu focus uniform")
	frame.set_focused(true)
	eq(frame._material.get_shader_parameter("focus"), 1.0, "menu focus on")
	frame.queue_free()
	host.queue_free()


# --- Combat polish ------------------------------------------------------

func _test_combat_polish() -> void:
	var combat := CombatPolish.new()
	add_child(combat)
	combat.hit_at(Vector2(40, 20), 25)
	eq(combat.effect_count(), 2, "hit spawns popup + flash")
	combat.weakness_at(Vector2(50, 20), "fire")
	combat.break_at(Vector2(60, 20))
	check(combat.effect_count() >= 4, "weakness/break spawn effects")
	combat._process(2.0)
	eq(combat.effect_count(), 0, "effects expire")
	eq(combat.element_color("fire"), CombatPolish.ELEMENT_COLORS["fire"], "element colour")
	combat.max_effects = 2
	for i in 6:
		combat.hit_at(Vector2(i * 10, 10), 1)
	check(combat.effect_count() <= 4, "effect cap holds")
	combat.clear()
	eq(combat.effect_count(), 0, "clear empties effects")
	combat.queue_free()


# --- Mobile polish ------------------------------------------------------

func _test_mobile_polish() -> void:
	var mobile := MobilePolish.new()
	add_child(mobile)
	mobile.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for viewport in [Vector2(390, 844), Vector2(844, 390)]:
		mobile.size = viewport
		mobile._layout()
		eq(mobile.action_names().size(), 8, "eight touch actions")
		check(mobile.min_target_size() >= MobilePolish.MIN_TARGET,
			"touch targets >= 44px at %s" % str(viewport))
		for rect in mobile.touch_targets():
			check(_rect_origin_ok(rect),
				"touch target in viewport origin %s" % str(viewport))
			check(_rect_fits(rect, viewport),
				"touch target in viewport bounds %s" % str(viewport))
	var pressed: Array = []
	mobile.action_pressed.connect(func(action: String) -> void: pressed.append(action))
	var button := mobile.get_node_or_null("Touch_interact") as Button
	check(button != null, "interact button exists")
	if button != null:
		button.pressed.emit()
	eq(pressed, ["interact"], "touch action signal")
	mobile.queue_free()


# --- Icons --------------------------------------------------------------

func _test_icons() -> void:
	var icons := ["element-fire", "element-ice", "element-thunder", "element-wind",
		"element-earth", "element-light", "element-dark", "status-break",
		"status-guard", "status-boost", "ui-crystal"]
	for icon in icons:
		var path := "res://assets/env/icons/%s.svg" % icon
		check(ResourceLoader.exists(path), "icon exists " + icon)
		var texture := load(path) as Texture2D
		check(texture != null and texture.get_width() > 0, "icon imports " + icon)


# --- Integration hooks --------------------------------------------------

func _test_kit_hooks() -> void:
	var host := Node2D.new()
	add_child(host)
	var layer := TileMapLayer.new()
	host.add_child(layer)
	var mat := VfxKit.attach_water(layer, VfxTier.Tier.LOW)
	check(layer.material == mat, "attach_water sets material")
	eq(mat.get_shader_parameter("wobble_pixels"), 0.0, "attach_water low tier")
	eq(mat.get_shader_parameter("ellipse_mask"), false, "tilemap water has no ellipse clip")

	var actor := Node2D.new()
	host.add_child(actor)
	var shadow := VfxKit.add_contact_shadow(actor, 8.0, host)
	check(shadow != null and shadow.get_parent() == host, "add_contact_shadow parents to host")

	var light := VfxKit.add_crystal_light(host, Vector2(5, 5), 30.0, Color.TEAL, VfxTier.Tier.LOW)
	check(light != null and light.get_parent() == host, "add_crystal_light parents to host")

	var particles := VfxKit.add_ambient(host, Rect2(0, 0, 100, 100), "dust", VfxTier.Tier.LOW)
	eq(particles.particle_total(), 6, "add_ambient dust low")

	var atmosphere := VfxKit.add_atmosphere(host, "forest", VfxTier.Tier.LOW)
	eq(atmosphere.region, "forest", "add_atmosphere region")

	var world := Node2D.new()
	host.add_child(world)
	var water := TileMapLayer.new()
	water.name = "Water"
	world.add_child(water)
	var actors := Node2D.new()
	actors.name = "Actors"
	world.add_child(actors)
	for i in 3:
		var unit := Node2D.new()
		unit.name = "Unit%d" % i
		actors.add_child(unit)
	var result := VfxKit.install_world(host, world, "cave", VfxTier.Tier.LOW)
	check(result["water"] != null, "install_world attaches water")
	eq((result["shadows"] as Array).size(), 3, "install_world shadows every actor")
	eq((result["atmosphere"] as Atmosphere).region, "cave", "install_world atmosphere")
	check(result["particles"] != null, "install_world particles")
	host.queue_free()
