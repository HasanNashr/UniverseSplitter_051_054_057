shader_type canvas_item;
// Diagonal reveal mask for the Vector Flow menu illustrations.
// progress 0 hides the artwork, 1 shows it fully; the edge stays soft so the
// switch animation reads as a wipe instead of a hard cut.
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float softness : hint_range(0.01, 0.6) = 0.22;
uniform vec2 direction = vec2(1.0, -0.55);

void fragment() {
	vec2 dir = normalize(direction);
	float along = dot(UV, dir) * 0.5 + 0.5;
	float edge = smoothstep(along - softness, along, progress);
	COLOR.a *= edge;
}
