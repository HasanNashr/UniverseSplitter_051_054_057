class_name VfxKit
extends RefCounted
## Drop-in integration helpers for the Phase 11 HD-2D visual kit.
##
## Nothing here mutates gameplay state. Call install_world() from the scene
## that owns the field, or compose the smaller helpers by hand. All hooks are
## optional and tier-gated; see docs/phase11-visual.md.
##
## Port ke Rust (gdext): VvVfxKit memutuskan parameter air dan izin point light
## bila ekstensi dimuat; pembuatan node, parenting dan material tetap di sini.
## Jika tidak, metode jatuh ke implementasi GDScript asli (_gd_).

static func attach_water(water_layer: CanvasItem, tier := VfxTier.Tier.MEDIUM,
		reduced_motion := false) -> ShaderMaterial:
	var mat := WaterVfx.make_material(reduced_motion)
	var params := _water_params(tier)
	for key in params:
		mat.set_shader_parameter(key, params[key])
	water_layer.material = mat
	return mat


static func add_contact_shadow(actor: Node2D, radius := 10.0, host: Node = null) -> ContactShadow:
	var parent: Node = host if host != null else actor.get_parent()
	if parent == null:
		return null
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow.radius = radius
	parent.add_child(shadow)
	shadow.track(actor)
	return shadow


static func add_crystal_light(host: Node2D, at: Vector2, radius := 48.0,
		color := Color(0.42, 0.95, 0.82), tier := VfxTier.Tier.MEDIUM) -> CrystalLight:
	var light := CrystalLight.new()
	light.name = "CrystalLight"
	light.position = at
	light.radius = radius
	light.light_color = color
	light.enable_point_light = _crystal_point_light(tier)
	host.add_child(light)
	return light


static func add_ambient(host: Node2D, area: Rect2, preset := "mixed",
		tier := VfxTier.Tier.MEDIUM) -> AmbientParticles:
	var particles := AmbientParticles.new()
	particles.name = "AmbientParticles"
	host.add_child(particles)
	particles.configure(preset, area, tier)
	return particles


static func add_atmosphere(host: Node, region := "village",
		tier := VfxTier.Tier.MEDIUM) -> Atmosphere:
	var atmosphere := Atmosphere.new()
	atmosphere.name = "Atmosphere"
	atmosphere.region = region
	atmosphere.tier = tier
	host.add_child(atmosphere)
	return atmosphere


## Convenience install for the existing field scene:
##   var vfx := VfxKit.install_world(self, $WorldView, "forest")
## It looks up the conventional child names ("Water", "Actors") defensively,
## so a missing node simply skips that hook.
static func install_world(host: Node, world_view: Node2D, region := "village",
		tier := -1) -> Dictionary:
	if tier < 0:
		tier = VfxTier.current_tier()
	var out := {
		"tier": tier,
		"water": null,
		"shadows": [],
		"atmosphere": null,
		"particles": null,
	}
	var water := world_view.get_node_or_null("Water")
	if water is CanvasItem:
		out["water"] = attach_water(water, tier)
	var actors := world_view.get_node_or_null("Actors")
	if actors is Node2D:
		var limit := int(VfxTier.budget(tier)["contact_shadows"])
		var shadows: Array = out["shadows"]
		for child in actors.get_children():
			if shadows.size() >= limit:
				break
			if child is Node2D and not (child is ContactShadow):
				var shadow := add_contact_shadow(child, 9.0, world_view)
				if shadow != null:
					shadows.append(shadow)
		out["shadows"] = shadows
	var viewport_rect := world_view.get_viewport_rect()
	out["particles"] = add_ambient(world_view, Rect2(Vector2.ZERO, viewport_rect.size),
		"mixed", tier)
	out["atmosphere"] = add_atmosphere(host, region, tier)
	return out


static func _water_params(tier: int) -> Dictionary:
	if ClassDB.class_exists("VvVfxKit"):
		return ClassDB.class_call_static("VvVfxKit", "water_params", tier)
	return _gd_water_params(tier)


static func _crystal_point_light(tier: int) -> bool:
	if ClassDB.class_exists("VvVfxKit"):
		return ClassDB.class_call_static("VvVfxKit", "crystal_point_light", tier,
			int(VfxTier.budget(tier)["point_lights"]))
	return _gd_crystal_point_light(tier)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_water_params(tier: int) -> Dictionary:
	return {
		"ellipse_mask": false,
		"caustic_strength": 0.18 if tier == VfxTier.Tier.LOW else 0.35,
		"wobble_pixels": 0.0 if tier == VfxTier.Tier.LOW else 0.35,
	}


static func _gd_crystal_point_light(tier: int) -> bool:
	return int(VfxTier.budget(tier)["point_lights"]) > 0 and tier == VfxTier.Tier.HIGH
