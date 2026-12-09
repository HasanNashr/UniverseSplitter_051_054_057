// Vector Flow crystal focus frame (Phase 11 menu polish).
// Draws an animated facet border around a Control. Used by MenuPolish.
shader_type canvas_item;

uniform vec4 accent : source_color = vec4(0.22, 0.80, 0.74, 1.0);
uniform vec4 gold : source_color = vec4(0.85, 0.70, 0.45, 1.0);
uniform float focus : hint_range(0.0, 1.0) = 1.0;
uniform float line_width : hint_range(0.002, 0.08) = 0.018;
uniform bool reduced_motion = false;

void fragment() {
	vec2 uv = UV;
	vec2 r = abs(uv - 0.5) * 2.0;
	float edge = max(r.x, r.y);
	float inner = 1.0 - line_width;
	float border = smoothstep(inner - 0.012, inner, edge);
	float t = reduced_motion ? 0.0 : TIME;
	float sheen = 0.6 + 0.4 * sin(uv.x * 18.0 - t * 2.2 + uv.y * 7.0);
	vec3 col = mix(accent.rgb, gold.rgb, 0.5 + 0.5 * sin(uv.x * 9.0 + t * 0.9));
	// Facet notches at the four corners give the frame a cut-gem silhouette.
	vec2 corner = step(vec2(0.72), r);
	float notch = corner.x * corner.y * step(edge, 0.985);
	float alpha = border * (0.35 + 0.65 * focus) * sheen + notch * 0.18 * focus;
	COLOR = vec4(col, clamp(alpha, 0.0, 1.0));
}
