shader_type spatial;
// The arena's floor: scorched ground (ash_surface), glowing hot round the vents
// (the vents' real light sources).

global uniform vec3 world_origin_offset;
/** Share of its highlight that the floor of a crack keeps (1 = as the ground beside it). The Look's. */
global uniform float crack_shine;

#include "res://src/world/shaders/ash_surface.gdshaderinc"

group_uniforms hot_ground;
/** Glowing patches: canonical x, canonical z, radius (m), energy on hot_color (1.9 is about 1400 K). */
uniform vec4 hot_spots[8];
/** How many entries of hot_spots are used. */
uniform int hot_spot_count = 0;
/** Colour of the glowing ground (sRGB). */
uniform vec3 hot_color : source_color = vec3(1.0, 0.36, 0.0);
/** Up to how far from the middle of a glowing patch, lit or put out, the ground is all cracks, and from where it is like the rest, metres. */
uniform vec2 scorched_m = vec2(2.6, 8.0);

// Largest reach of a hot spot's ragged edge, in radii: 0.75 + 0.25 * 1 + 0.2 * 0.5.
const float RAGGED_MAX = 1.1;

varying vec3 scene_position;

void vertex() {
	scene_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 local_xz = scene_position.xz;
	vec2 offset_xz = world_origin_offset.xz;
	// The ragged edge of the hot ground reaches at most RAGGED_MAX radii, so the
	// noise behind it is only paid for near a vent.
	float heat = 0.0;
	float nearest_r = RAGGED_MAX;
	float nearest = 1.0e3;
	for (int i = 0; i < hot_spot_count; i++) {
		vec4 h = hot_spots[i];
		float off = length(local_xz - (h.xy - offset_xz));
		nearest = min(nearest, off);
		nearest_r = min(nearest_r, off / h.z);
	}
	float scorched = 0.0;
	if (nearest < scorched_m.y) {
		nearest += (scorched_m.y - scorched_m.x) * 0.6 * lattice_noise(local_xz, offset_xz, 2.0, 15);
		scorched = 1.0 - smoothstep(scorched_m.x, scorched_m.y, nearest);
	}
	AshSurface ground = ash_surface(local_xz, offset_xz, 1.0, 1.0, scorched, vec2(0.0));

	// Hot ground round the vents: soot-dark, rough, glowing most along the cracks.
	if (nearest_r < RAGGED_MAX) {
		float ragged = 0.75 + 0.25 * ground.broad + 0.2 * (lattice_noise(local_xz, offset_xz, 1.0, 8) - 0.5);
		for (int i = 0; i < hot_spot_count; i++) {
			vec4 h = hot_spots[i];
			float r = length(local_xz - (h.xy - offset_xz)) / h.z;
			float body = 1.0 - smoothstep(0.0, ragged, r);
			heat = max(heat, h.w * body * body);
		}
	}
	ground.albedo = mix(ground.albedo, crack_albedo, clamp(heat, 0.0, 1.0) * 0.7);
	ground.roughness = mix(ground.roughness, 0.95, clamp(heat, 0.0, 1.0));
	EMISSION = ground.emission + hot_color * heat * mix(0.55, 1.0, ground.crack);

	vec3 facing = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = ground.albedo;
	ROUGHNESS = ground.roughness;
	SPECULAR = 0.35 * mix(1.0, crack_shine, ground.crack);
	AO = ground.occlusion;
	// The low sun reaches a crack floor only past its walls: there the occlusion
	// takes direct light too, elsewhere it is sky light only.
	AO_LIGHT_AFFECT = ground.crack;
	NORMAL = normalize((VIEW_MATRIX * vec4(bend_relief(ground.relief, facing), 0.0)).xyz);
}
