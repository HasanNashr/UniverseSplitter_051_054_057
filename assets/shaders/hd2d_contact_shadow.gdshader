// HD-2D contact shadow (Phase 11).
// Soft elliptical blob drawn under an actor's feet. No texture needed.
shader_type canvas_item;

uniform vec4 shadow_color : source_color = vec4(0.02, 0.04, 0.07, 0.5);
uniform float softness : hint_range(0.05, 1.0) = 0.6;
uniform float squash : hint_range(0.1, 1.0) = 0.42;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV - 0.5;
	p.y /= max(squash, 0.001);
	float d = length(p) * 2.0;
	float a = 1.0 - smoothstep(1.0 - softness, 1.0, d);
	COLOR = vec4(shadow_color.rgb, shadow_color.a * a * strength);
}
