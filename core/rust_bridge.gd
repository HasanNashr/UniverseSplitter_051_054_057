extends RefCounted
## Jembatan shim GDScript -> kelas Rust (GDExtension).
##
## gdext 0.5.x menolak Array bertipe (Array[Vector2i], Array[String], ...)
## untuk parameter Rust bertipe Array<Variant>. Shim mengubahnya menjadi
## Array tanpa tipe lebih dulu. Array tanpa tipe dikembalikan apa adanya.

static func plain(values: Array) -> Array:
	if not values.is_typed():
		return values
	var out: Array = []
	out.assign(values)
	return out


static func plain_variant(value: Variant) -> Variant:
	if value is Array:
		return plain(value)
	return value


## Report the backend used by Main after its first dispatch. Export presets
## can opt into this console line without adding any gameplay or browser API.
static func log_startup_backend(main_used_rust: bool) -> void:
	var expect_rust := OS.has_feature("vv_rust")
	if not (OS.is_debug_build() or expect_rust or OS.has_feature("vv_presentation")
			or "--rust-diagnostics" in OS.get_cmdline_user_args()):
		return
	var probe: Object = ClassDB.instantiate("VvProbe") if ClassDB.class_exists("VvProbe") else null
	if main_used_rust and probe != null and probe.call("ping") == "pong":
		print("[VV-RUST] backend=rust entry=VvMain.preview_mode probe=pong")
	elif expect_rust or main_used_rust or probe != null:
		push_error("[VV-RUST] Expected Rust startup dispatch and probe. Check the exported GDExtension.")
	else:
		print("[VV-RUST] backend=gdscript entry=Main._gd_preview_mode")
