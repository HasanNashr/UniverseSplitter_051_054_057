// HD-2D water surface (Phase 11).
// Attach to the existing water TileMapLayer, or to a Sprite2D patch.
// Cheap by design: one texture fetch set, no screen texture, no framebuffer copy.
shader_type canvas_item;
render_mode blend_mix;

uniform vec4 shallow_tint : source_color = vec4(0.36, 0.72, 0.68, 1.0);
uniform vec4 deep_tint : source_color = vec4(0.05, 0.22, 0.32, 1.0);
uniform vec4 foam_color : source_color = vec4(0.82, 0.94, 0.90, 1.0);
uniform float flow_speed : hint_range(0.0, 2.0) = 0.45;
uniform float caustic_strength : hint_range(0.0, 1.0) = 0.35;
uniform float foam_strength : hint_range(0.0, 1.0) = 0.45;
uniform float wobble_pixels : hint_range(0.0, 2.0) = 0.35;
uniform bool reduced_motion = false;
uniform vec4 reflection_color : source_color = vec4(0.66, 0.85, 0.87, 1.0);
uniform float reflection_strength : hint_range(0.0, 1.0) = 0.0;
// Patch mode (standalone water sprite): clip to an ellipse so the pond has no
// rectangular corners. Leave false when applied to a water TileMapLayer.
uniform bool ellipse_mask = false;

void fragment() {
	if (ellipse_mask) {
		vec2 q = (UV - 0.5) * 2.0;
		if (q.x * q.x + q.y * q.y > 1.0) {
			discard;
		}
	}
	vec2 uv = UV;
	float t = reduced_motion ? 0.0 : TIME * flow_speed;
	vec2 texel = TEXTURE_PIXEL_SIZE * wobble_pixels;
	vec2 wobble = vec2(
		sin(uv.y * 42.0 + t * 2.4),
		cos(uv.x * 38.0 + t * 1.9)
	) * texel;
	vec4 base = texture(TEXTURE, uv + wobble);
	if (base.a < 0.05) {
		COLOR = base;
	} else {
		float band = 0.5 + 0.5 * sin((uv.x + uv.y) * 90.0 + t * 3.2);
		float depth = 0.5 + 0.5 * sin(uv.y * 9.0 + t * 0.8);
		vec3 col = mix(deep_tint.rgb, shallow_tint.rgb, depth * 0.55 + band * 0.18);
		col = mix(base.rgb, col, 0.55);
		col += vec3(0.08, 0.12, 0.10) * band * caustic_strength;

		// Foam only where the water mask ends (cheap 2-tap edge estimate).
		float nx = texture(TEXTURE, uv + vec2(texel.x * 2.0, 0.0)).a;
		float ny = texture(TEXTURE, uv + vec2(0.0, texel.y * 2.0)).a;
		float edge = 1.0 - min(nx, ny);
		float foam = edge * (0.55 + 0.45 * sin(t * 2.0 + uv.x * 24.0 + uv.y * 12.0));
		col = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0) * foam_strength);
		col = mix(col, reflection_color.rgb, reflection_strength * smoothstep(0.68, 1.0, band));
		COLOR = vec4(col, base.a);
	}
}
