// HD-2D atmosphere grade (Phase 11).
// Region tint + vignette + ordered dither on a single full-rect quad.
// No screen texture: the quad is mixed over the already-rendered world.
shader_type canvas_item;

uniform vec4 top_tint : source_color = vec4(0.05, 0.18, 0.24, 1.0);
uniform vec4 bottom_tint : source_color = vec4(0.10, 0.07, 0.12, 1.0);
uniform vec4 vignette_color : source_color = vec4(0.01, 0.02, 0.04, 1.0);
uniform float tint_strength : hint_range(0.0, 0.6) = 0.16;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.35;
uniform float vignette_softness : hint_range(0.05, 1.0) = 0.6;
uniform float dither_strength : hint_range(0.0, 0.1) = 0.02;
uniform bool reduced_motion = false;

void fragment() {
	vec2 uv = UV;
	vec3 tint = mix(top_tint.rgb, bottom_tint.rgb, smoothstep(0.0, 1.0, uv.y));
	float d = distance(uv, vec2(0.5, 0.45)) * 1.35;
	float vig = smoothstep(1.0 - vignette_softness, 1.0, d) * vignette_strength;
	vec3 col = mix(tint, vignette_color.rgb, vig);
	float a = tint_strength + vig;
	float dither = fract(sin(dot(uv * 1024.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	col += dither * dither_strength;
	COLOR = vec4(col, clamp(a, 0.0, 0.85));
}
