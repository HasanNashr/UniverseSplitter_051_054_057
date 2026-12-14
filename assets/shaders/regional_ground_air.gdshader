shader_type canvas_item;
render_mode unshaded;

uniform vec4 fog_tint : source_color = vec4(0.8, 0.85, 0.78, 1.0);
uniform float density = 0.08;
uniform float shaft_strength = 0.0;
uniform vec2 shaft_direction = vec2(0.83, 0.55);
uniform bool reduced_motion = false;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float drift = reduced_motion ? 0.0 : TIME * 0.09;
	float bands = sin(dot(world, vec2(0.019, 0.031)) + drift);
	float crossfade = sin(dot(world, vec2(-0.021, 0.008)) - drift);
	float amount = smoothstep(-0.25, 1.48, bands + crossfade * 0.55);
	float shaft = 0.0;
	if (shaft_strength > 0.0) {
		vec2 across = vec2(-shaft_direction.y, shaft_direction.x);
		float stripe = sin(dot(world, across) * 0.041);
		shaft = smoothstep(0.64, 0.97, stripe) * amount * shaft_strength;
	}
	COLOR = vec4(fog_tint.rgb, density * amount + shaft);
}
