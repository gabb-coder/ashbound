// What the streams and the whirls of ash share: the ground under them, noise,
// and how dust takes light.

uniform sampler2D ground : filter_nearest, repeat_disable;
uniform float ground_step = 2.0;
uniform vec3 tint : source_color = vec3(0.64, 0.58, 0.51);
// How much of the sun's light dust sends on, whichever way it faces: it hangs
// in the air and has no side.
const float SCATTER = 0.42;

float height_at(vec2 at) {
	vec2 on = clamp(at / ground_step, vec2(0.0), vec2(textureSize(ground, 0)) - 1.001);
	ivec2 cell = ivec2(floor(on));
	vec2 part = on - vec2(cell);
	float north = mix(texelFetch(ground, cell, 0).r, texelFetch(ground, cell + ivec2(1, 0), 0).r, part.x);
	float south = mix(
		texelFetch(ground, cell + ivec2(0, 1), 0).r, texelFetch(ground, cell + ivec2(1, 1), 0).r, part.x);
	return mix(north, south, part.y);
}

float chance(vec2 at) {
	vec3 mixed = fract(vec3(at.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = at - cell;
	part = part * part * (3.0 - 2.0 * part);
	return mix(
		mix(chance(cell), chance(cell + vec2(1.0, 0.0)), part.x),
		mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), part.x), part.y);
}
