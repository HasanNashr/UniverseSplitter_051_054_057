// HD-2D combat hit flash / weakness burst (Phase 11).
// One quad, no textures, driven by the `progress` uniform from CombatPolish.
shader_type canvas_item;
render_mode blend_add;

uniform vec4 flash_color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float rays : hint_range(4.0, 24.0) = 10.0;
uniform bool reduced_motion = false;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float spikes = 0.5 + 0.5 * cos(ang * rays);
	float radius = 0.25 + progress * 0.75;
	float core = smoothstep(radius, radius * 0.2, d);
	float ring = smoothstep(radius, radius - 0.12, d) - smoothstep(radius - 0.18, radius - 0.3, d);
	float fade = 1.0 - progress;
	float a = core * fade + ring * spikes * fade * 0.8;
	if (reduced_motion) {
		a = core * fade * 0.6;
	}
	COLOR = vec4(flash_color.rgb, a * flash_color.a);
}
