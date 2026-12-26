shader_type spatial;
// Streams of pale dust running over the ground with the wind: ribbons that
// lie along it, each instance one, all in a square that goes along with the
// eye and is filled again at its far side. A ribbon stays where it is over
// the ground but for the wind. Soft at its edges by its own shape: what reads
// the depth of the picture draws nothing in Compatibility.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

#include "res://src/world/scenery/air/ash_dust.gdshaderinc"

// All in the frame of the ground's first height, m.
uniform vec2 eye;
// The canonical place of that height, within one box.
uniform vec2 anchor;
uniform float box = 84.0;
uniform vec2 toward = vec2(0.97, 0.24);
// How far the wind has carried the slow, middling and quick ones, within one box.
uniform vec2 carried[3];
uniform float strength = 0.0;
uniform float from_strength = 0.2;
uniform float full_strength = 0.9;
uniform vec2 shortest = vec2(4.0, 0.35);
uniform vec2 longest = vec2(11.0, 1.1);
uniform float rise = 0.14;
uniform float fades_from = 22.0;
uniform float fades_to = 40.0;
uniform float opacity = 0.4;
uniform float seconds = 0.0;
// Places without: x and z of the middle, how far round it, and the edge.
uniform vec4 quiet[3];

varying vec2 on_ribbon;
varying float shown;
varying float seed;
varying float wide;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	vec2 size = mix(shortest, longest, own.z);
	vec2 along = normalize(toward);
	vec2 side = vec2(-along.y, along.x);
	int speed = int(floor(own.w * 2.999));
	vec2 seat = own.xy * box + carried[speed] - anchor;
	vec2 middle = eye + mod(seat - eye + box * 0.5, box) - box * 0.5;
	float on = VERTEX.x * size.x;
	// It snakes, more toward its tail.
	float bend = sin(on * 0.55 + own.x * 40.0 - seconds * 1.3) * 0.32
		+ sin(on * 0.21 + own.y * 40.0 + seconds * 0.5) * 0.7;
	vec2 at = middle + along * on + side * (VERTEX.z * size.y + bend);
	float up = 0.03 + rise * (0.5 + own.z) * (1.0 - abs(VERTEX.z) * 2.0);
	VERTEX = vec3(at.x, height_at(at) + up, at.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
	on_ribbon = vec2(on, UV.y);
	wide = size.y;
	seed = own.x * 61.0 + own.y * 17.0;
	float away = distance(at, eye);
	// One by one, as the wind gets up.
	float raised = from_strength + own.y * own.x * (full_strength - from_strength);
	shown = smoothstep(raised, raised + 0.22, strength) * smoothstep(0.0, 0.22, UV.x)
		* (1.0 - smoothstep(0.55, 1.0, UV.x)) * smoothstep(1.2, 4.0, away)
		* (1.0 - smoothstep(fades_from, fades_to, away));
	for (int place = 0; place < 3; place++) {
		shown *= smoothstep(quiet[place].z, quiet[place].z + quiet[place].w, distance(at, quiet[place].xy) + 0.001);
	}
}

void fragment() {
	float across = 1.0 - abs(on_ribbon.y * 2.0 - 1.0);
	// Threads in it, drawn out along the wind and running through it, that
	// wander: they part and join.
	float wander = noise(vec2(on_ribbon.x * 0.35 - seconds * 0.8 + seed, seed)) * 1.6;
	float over = on_ribbon.y * wide + wander;
	float threads = noise(vec2(on_ribbon.x * 0.55 - seconds * 2.4 + seed, over * 2.6 + seed)) * 0.6
		+ noise(vec2(on_ribbon.x * 1.5 - seconds * 5.5 + seed, over * 6.5 + seed * 2.0)) * 0.4;
	float gaps = 0.25 + 0.75 * smoothstep(0.25, 0.65, noise(
		vec2(on_ribbon.x * 0.3 - seconds * 0.5 + seed * 3.0, over * 0.7 + seed)));
	ALBEDO = tint;
	ALPHA = opacity * shown * gaps * smoothstep(0.0, 0.8, across) * smoothstep(0.36, 0.74, threads);
}

void light() {
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * SCATTER / PI;
}
