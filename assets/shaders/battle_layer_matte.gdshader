shader_type canvas_item;
render_mode unshaded;

uniform vec2 join_y = vec2(0.35, 0.5);

void fragment() {
	// The Vol.5 lake extraction cuts the left and right trees across one
	// scanline. Retain the uninterrupted distant art at the cut, then reveal
	// the lower shoreline and props. The central bank keeps its original alpha.
	float sides = max(1.0 - smoothstep(0.20, 0.25, UV.x), smoothstep(0.88, 0.94, UV.x));
	float keep = smoothstep(join_y.x, join_y.y, UV.y);
	COLOR.a *= mix(1.0, keep, sides);
}
