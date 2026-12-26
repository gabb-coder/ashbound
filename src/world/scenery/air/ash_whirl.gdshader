shader_type spatial;
// A small whirl of dust: an open cone about the upright, turned inside out by
// its own noise, thin at its foot and gone at its head.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

#include "res://src/world/scenery/air/ash_dust.gdshaderinc"

uniform float opacity = 0.23;
// 0 before it gets up and once it has died down, 1 between.
uniform float life = 0.0;
uniform float seconds = 0.0;
uniform vec2 size = vec2(1.5, 2.6);

varying vec2 round_it;

void vertex() {
	float up = UV.y;
	float angle = UV.x * TAU;
	float wide = size.x * 0.5 * mix(0.28, 1.0, pow(up, 0.8)) * (0.6 + 0.4 * life);
	wide *= 1.0 + 0.16 * sin(angle * 2.0 + seconds * 5.0 + up * 6.0);
	vec2 lean = vec2(sin(seconds * 1.1 + up * 2.4), cos(seconds * 0.8 + up * 2.0)) * up * 0.24;
	vec3 at = vec3(cos(angle) * wide + lean.x, up * size.y * (0.5 + 0.5 * life), sin(angle) * wide + lean.y);
	NORMAL = vec3(cos(angle), 0.0, sin(angle));
	VERTEX = at;
	round_it = UV;
}

void fragment() {
	// Whole turns only: the noise has to meet itself behind.
	float turn = round_it.x * TAU + round_it.y * 5.0 + seconds * 4.5;
	vec2 on = vec2(cos(turn), sin(turn)) * 1.6;
	float threads = noise(on + vec2(round_it.y * 7.0 - seconds * 1.4, 3.0)) * 0.6
		+ noise(on * 2.3 + vec2(round_it.y * 15.0 - seconds * 2.6, 9.0)) * 0.4;
	float ends = smoothstep(0.0, 0.12, round_it.y) * (1.0 - smoothstep(0.35, 1.0, round_it.y));
	// Its rim is seen through more dust than its middle, but never as an edge.
	float facing = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = tint;
	ALPHA = opacity * life * ends * smoothstep(0.32, 0.8, threads) * smoothstep(0.0, 0.45, facing);
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * SCATTER / PI;
}
