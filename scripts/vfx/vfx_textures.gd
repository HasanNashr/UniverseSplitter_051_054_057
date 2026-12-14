class_name VfxTextures
extends RefCounted
## Tiny procedural textures for the Phase 11 visual kit.
##
## Generated once at runtime and cached, so the kit ships no binary art and
## needs no import step. All sizes are intentionally small (3-32 px).
##
## Port ke Rust (gdext): pembuatan piksel dihitung VvVfxTextures bila ekstensi
## dimuat; cache statis tetap di sini supaya tekstur yang sama dipakai ulang
## untuk key yang sama. Jika tidak, metode jatuh ke implementasi GDScript asli
## (_gd_).

const TAU := 6.283185307179586

static var _cache: Dictionary = {}


static func _cached(key: String, make: Callable) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = make.call()
	_cache[key] = tex
	return tex


static func clear_cache() -> void:
	_cache.clear()


## Soft radial glow, used for fireflies, dust and PointLight2D textures.
static func radial_soft(size: int, color: Color, power := 2.0, core := 0.3) -> Texture2D:
	var key := "radial:%d:%s:%.2f:%.2f" % [size, color.to_html(), power, core]
	return _cached(key, func() -> Texture2D:
		if ClassDB.class_exists("VvVfxTextures"):
			return ClassDB.class_call_static("VvVfxTextures", "radial_soft", size, color, power, core)
		return _gd_radial_soft(size, color, power, core)
	)


static func dust(size := 3) -> Texture2D:
	return radial_soft(size, Color(0.80, 0.86, 0.78, 0.55), 1.6, 0.2)


static func firefly(size := 8) -> Texture2D:
	return radial_soft(size, Color(1.0, 0.92, 0.62, 0.95), 2.2, 0.45)


## Small diamond leaf; two colours so it reads on both dark and light ground.
static func leaf(size := 5) -> Texture2D:
	var key := "leaf:%d" % size
	return _cached(key, func() -> Texture2D:
		if ClassDB.class_exists("VvVfxTextures"):
			return ClassDB.class_call_static("VvVfxTextures", "leaf", size)
		return _gd_leaf(size)
	)


## Seamless 32x24 water tile: two periodic wave bands plus foam crests.
static func water_tile(w := 32, h := 24) -> Texture2D:
	var key := "water:%d:%d" % [w, h]
	return _cached(key, func() -> Texture2D:
		if ClassDB.class_exists("VvVfxTextures"):
			return ClassDB.class_call_static("VvVfxTextures", "water_tile", w, h)
		return _gd_water_tile(w, h)
	)


## Cut-gem diamond used by the menu frame and reward toasts.
static func crystal_facet(size := 24, color := Color(0.22, 0.80, 0.74)) -> Texture2D:
	var key := "facet:%d:%s" % [size, color.to_html()]
	return _cached(key, func() -> Texture2D:
		if ClassDB.class_exists("VvVfxTextures"):
			return ClassDB.class_call_static("VvVfxTextures", "crystal_facet", size, color)
		return _gd_crystal_facet(size, color)
	)


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


static func _gd_radial_soft(size: int, color: Color, power := 2.0, core := 0.3) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := (size - 1) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x - center, y - center).length() / maxf(center, 1.0)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), power)
			a = maxf(a, core * (1.0 - smoothstep(0.0, 0.6, d)))
			img.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * a))
	return ImageTexture.create_from_image(img)


static func _gd_leaf(size := 5) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := (size - 1) * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x - center, y - center)
			# Rotated ellipse: thin, pointed leaf.
			var q := Vector2(p.x * 0.55 + p.y * 0.35, p.y * 1.25 - p.x * 0.15)
			var d := q.length() / maxf(center, 1.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			if a <= 0.05:
				continue
			var tone := 0.55 + 0.45 * clampf(1.0 - absf(q.x) / maxf(center, 1.0), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.55 * tone + 0.12, 0.62 * tone + 0.10, 0.22, a))
	return ImageTexture.create_from_image(img)


static func _gd_water_tile(w := 32, h := 24) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var deep := Color(0.06, 0.24, 0.34)
	var shallow := Color(0.22, 0.52, 0.52)
	var foam := Color(0.72, 0.90, 0.86)
	for y in h:
		for x in w:
			var u := float(x) / w
			var v := float(y) / h
			var wave := 0.5 + 0.5 * sin(TAU * (u * 2.0 + v))
			var ripple := 0.5 + 0.5 * sin(TAU * (u * 3.0 - v * 2.0))
			var c := deep.lerp(shallow, wave * 0.5 + ripple * 0.2)
			c = c.lerp(foam, pow(ripple, 8.0) * 0.35)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _gd_crystal_facet(size := 24, color := Color(0.22, 0.80, 0.74)) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := (size - 1) * 0.5
	for y in size:
		for x in size:
			var p := Vector2(x - center, y - center)
			var diamond := absf(p.x) + absf(p.y) * 1.35
			var a := clampf(1.0 - diamond / center, 0.0, 1.0)
			var edge := smoothstep(0.55, 0.95, 1.0 - diamond / center)
			var c := color.lerp(Color.WHITE, edge * 0.5)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.9))
	return ImageTexture.create_from_image(img)
