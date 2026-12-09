// HD-2D local crystal light (Phase 11).
// Additive radial glow used for the village crystal, portals and cave gems.
// Cheap fallback for a real PointLight2D: one quad, one radial falloff.
shader_type canvas_item;
render_mode blend_add;

uniform vec4 light_color : source_color = vec4(0.42, 0.95, 0.82, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.75;
uniform float falloff : hint_range(0.5, 6.0) = 2.4;
uniform float flicker : hint_range(0.0, 0.5) = 0.08;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.2;
uniform bool reduced_motion = false;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = clamp(length(p), 0.0, 1.0);
	float glow = pow(1.0 - d, falloff);
	float pulse = 1.0;
	if (!reduced_motion) {
		pulse = 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 5.0 + UV.x * 17.0 + UV.y * 11.0));
		pulse *= 1.0 + 0.04 * sin(TIME * pulse_speed);
	}
	COLOR = vec4(light_color.rgb, glow * intensity * pulse * light_color.a);
}
