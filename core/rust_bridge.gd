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
