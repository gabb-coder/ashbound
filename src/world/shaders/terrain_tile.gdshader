shader_type spatial;
// One tile of the open world's ground: a flat grid raised by a texture of
// heights, scorched ground (ash_surface) where soil holds and bare rock where it
// is too steep.
//
// No tile is seen to change. A tile twice the size, with half the detail, takes
// over at a set distance; before that the vertices the bigger tile lacks have
// slid onto its surface, and the way the ground faces has turned to match, so
// its light does not jump either. Tiles also have a skirt, which hangs from
// their edges and shows ground through any gap a rounding error leaves.
//
// The mesh is a square of whole numbers in x and z, one for each height; y is 0,
// or 1 for the lower edge of the skirt.

global uniform vec3 world_origin_offset;
/** Where the viewer is, scene x and z, m. The shadow pass draws from a camera of its own, so CAMERA_POSITION_WORLD will not do. */
global uniform vec2 terrain_eye;
/** Share of its highlight that the floor of a crack keeps (1 = as the ground beside it): its walls stand in the way of a low sun. The Look's. */
global uniform float crack_shine;

#include "res://src/world/shaders/ash_surface.gdshaderinc"

group_uniforms rock_layer;
// Anisotropic like the ash: a slope seen from its foot, or a side of the rock
// seen at a slant, is a smear without it. What it costs is kept down by leaving
// out the sides that would hardly show (rock_least_facing).
/** Rock albedo (sRGB texture, CC0 dark_rock). */
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
/** Rock normal map, OpenGL convention. */
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
/** Packed R = ambient occlusion, G = roughness, B = metal (unused). */
uniform sampler2D rock_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
/** Size of one rock tile, metres. Divides uv_wrap_m. */
uniform float rock_tile_m = 4.0;
/** The same for a second, bigger sample: ledges and joints that carry across a cliff and hide the repeats of the first. */
uniform float rock_macro_tile_m = 20.48;
/** Linear gain on the photographed albedo, which is of wet, very dark rock. */
uniform float rock_gain = 4.0;
/** Share of the photo's colour kept (0 = grey). */
uniform float rock_saturation : hint_range(0.0, 1.0) = 0.35;
/** Share of the bigger sample close up. Where the small one's detail is lost, only the bigger one is left. */
uniform float rock_macro_share : hint_range(0.0, 1.0) = 0.25;
/** How far rock must face along an axis (0 = square to it, 1 = straight along) to be mapped from that side at all. */
uniform float rock_least_facing : hint_range(0.0, 0.5) = 0.3;
/** How far the rock's own relief breaks up the line where soil ends (0 = not at all). */
uniform float rock_raggedness : hint_range(0.0, 2.0) = 0.8;
/** Ambient occlusion the rock photo has on average: hollows are darker than this, ridges lighter. */
uniform float rock_mean_occlusion : hint_range(0.0, 1.0) = 0.9;

group_uniforms world;
/** Height of the ground's facing (normal.y) from which there is only rock, and up to which there is some. Set by TerrainView from TerrainSettings. */
uniform vec2 rock_facing = vec2(0.766, 0.848);
/** The level's own ground: lowest and highest canonical x and z, m. Set by TerrainView. */
uniform vec4 pad = vec4(0.0);
/** How far tiles pass under the level's own ground, m. Set by TerrainView. */
uniform float pad_clearance = 0.5;
/** Places levelled for something to stand on (SiteStamp): ground that was dug and rolled has no cracks. Canonical x and z of the middle, and the way to the other end of a cutting, m. Set by TerrainView. */
uniform vec4 levelled_places[8];
/** How far from its middle each has no cracks at all, and from where they are whole again, m. Set by TerrainView. */
uniform vec2 levelled_reach[8];
uniform int levelled_count = 0;
/** Heights beyond each edge of the tile in height_map. Set by TerrainView. */
uniform int edge_heights = 2;

group_uniforms tile;
/** Heights of the tile, m. Set by TerrainTile, like all below. */
uniform sampler2D height_map : filter_nearest, repeat_disable;
/** Metres between heights. */
uniform float spacing = 1.0;
/** Canonical x and z of the tile's lowest corner, m. */
uniform vec2 tile_corner = vec2(0.0);
/** Distances from the viewer between which the ground slides onto the next bigger tile's, m. */
uniform vec2 morph_range = vec2(1.0e9, 2.0e9);
/** Depth of the skirt, m. */
uniform float skirt_depth = 0.0;

varying vec3 scene_position;
// Rise of the ground toward +x and +z, m per m.
varying vec2 rise;
// Share of their width that cracks have.
varying float cracking;

float height_at(ivec2 at) {
	return texelFetch(height_map, at + ivec2(edge_heights), 0).r;
}

vec2 rise_at(ivec2 at, int reach) {
	ivec2 east = ivec2(reach, 0);
	ivec2 south = ivec2(0, reach);
	return vec2(height_at(at + east) - height_at(at - east), height_at(at + south) - height_at(at - south))
			/ (2.0 * float(reach) * spacing);
}

float cracking_at(vec2 canonical) {
	float share = 1.0;
	for (int i = 0; i < levelled_count; i++) {
		vec2 off = canonical - levelled_places[i].xy;
		vec2 run = levelled_places[i].zw;
		float along = clamp(dot(off, run) / max(dot(run, run), 1.0), 0.0, 1.0);
		share = min(share, smoothstep(levelled_reach[i].x, levelled_reach[i].y, length(off - along * run)));
	}
	return share;
}

void vertex() {
	ivec2 at = ivec2(round(VERTEX.xz));
	vec2 xz = vec2(at) * spacing;
	float height = height_at(at);
	rise = rise_at(at, 1);
	vec2 scene_xz = (MODEL_MATRIX * vec4(xz.x, 0.0, xz.y, 1.0)).xz;
	float morph = smoothstep(morph_range.x, morph_range.y, distance(scene_xz, terrain_eye));
	if (morph > 0.0) {
		// The bigger tile has every other vertex, and splits its squares from
		// (x + 1, z) to (x, z + 1) as this one does. A vertex it lacks lies half
		// way between two that it has.
		ivec2 between = ivec2(at.x & 1, -(at.y & 1));
		ivec2 one = at + between;
		ivec2 other = at - between;
		height = mix(height, 0.5 * (height_at(one) + height_at(other)), morph);
		rise = mix(rise, 0.5 * (rise_at(one, 2) + rise_at(other, 2)), morph);
	}
	// Pass under the level's own ground, but meet it at its edge.
	vec2 canonical = tile_corner + xz;
	if (all(greaterThan(canonical, pad.xy)) && all(lessThan(canonical, pad.zw))) {
		height -= pad_clearance;
	}
	cracking = cracking_at(canonical);
	VERTEX = vec3(xz.x, height - VERTEX.y * skirt_depth, xz.y);
	NORMAL = normalize(vec3(-rise.x, 1.0, -rise.y));
	scene_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

struct Rock {
	vec3 albedo;
	vec3 arm;
	// How its relief bends the way the rock faces.
	vec3 bend;
};

// One side's view of the rock, seen along an axis, added to `rock` by its
// share. The axis the relief leans along for each way across the photo is
// `across` and `up`. `at` and its change per pixel are in rock tiles.
void add_rock_side(inout Rock rock, float share, vec2 at, vec2 at_dx, vec2 at_dy, vec3 across, vec3 up) {
	if (share <= 0.0) {
		return;
	}
	rock.albedo += textureGrad(rock_albedo, at, at_dx, at_dy).rgb * share;
	rock.arm += textureGrad(rock_arm, at, at_dx, at_dy).rgb * share;
	vec3 relief = unpack_normal(textureGrad(rock_normal, at, at_dx, at_dy));
	rock.bend += (across * relief.x + up * relief.y) * share;
}

// Rock mapped from three sides, so that it does not smear down a cliff. `share`
// says how much each side counts.
Rock rock_sample(vec3 at, vec3 at_dx, vec3 at_dy, vec3 share) {
	Rock rock = Rock(vec3(0.0), vec3(0.0), vec3(0.0));
	const vec2 DOWN = vec2(1.0, -1.0);
	const vec3 X = vec3(1.0, 0.0, 0.0);
	const vec3 Y = vec3(0.0, 1.0, 0.0);
	const vec3 Z = vec3(0.0, 0.0, 1.0);
	add_rock_side(rock, share.x, at.zy * DOWN, at_dx.zy * DOWN, at_dy.zy * DOWN, Z, Y);
	add_rock_side(rock, share.y, at.xz, at_dx.xz, at_dy.xz, X, -Z);
	add_rock_side(rock, share.z, at.xy * DOWN, at_dx.xy * DOWN, at_dy.xy * DOWN, X, Y);
	return rock;
}

// The rock at canonical `at` (wrapped), m, that faces `facing` (world space).
// Takes the change of `at` per pixel, since not every pixel comes here.
Rock rock_surface(vec3 at, vec3 at_dx, vec3 at_dy, vec3 facing, float detail) {
	// A side that would hardly show is not worth its three textures.
	vec3 share = pow(max(abs(facing) - rock_least_facing, vec3(0.0)), vec3(3.0));
	share /= share.x + share.y + share.z;
	float macro = rock_macro_tile_m;
	Rock rock = rock_sample(at / macro, at_dx / macro, at_dy / macro, share);
	float small_share = (1.0 - rock_macro_share) * detail;
	if (small_share > 0.0) {
		float tile = rock_tile_m;
		Rock small = rock_sample(at / tile, at_dx / tile, at_dy / tile, share);
		rock.albedo = mix(rock.albedo, small.albedo, small_share);
		rock.arm = mix(rock.arm, small.arm, small_share);
		rock.bend += small.bend * detail;
	}
	float gain = rock_gain;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Compatibility works in sRGB until after this shader (gles3/shaders/scene.glsl).
	gain = pow(rock_gain, 1.0 / 2.2);
#endif
	rock.albedo = mix(vec3(dot(rock.albedo, LUMA)), rock.albedo, rock_saturation) * gain;
	return rock;
}

void fragment() {
	AshSurface ground = ash_surface_cracked(scene_position.xz, world_origin_offset.xz, cracking);
	vec3 smooth_facing = normalize(vec3(-rise.x, 1.0, -rise.y));
	vec3 facing = bend_relief(ground.relief, smooth_facing);

	// The same sum as TerrainGenerator.rock_share, which decides what a foot or
	// a round meets.
	float rock_share = 1.0 - smoothstep(rock_facing.x, rock_facing.y, smooth_facing.y);
	vec3 at_dx = dFdx(scene_position);
	vec3 at_dy = dFdy(scene_position);
	if (rock_share > 0.0) {
		vec3 wrapped = scene_position + mod(world_origin_offset, vec3(uv_wrap_m));
		Rock rock = rock_surface(wrapped, at_dx, at_dy, smooth_facing, ground.detail);
		// Soil lies longest in the hollows of the rock; half and half stays so.
		float edge = rock_share + (rock.arm.r - rock_mean_occlusion) * rock_raggedness * rock_share * (1.0 - rock_share) * 4.0;
		float bare = smoothstep(0.35, 0.65, edge);
		rock.albedo *= 1.0 + macro_brightness * (ground.broad + ground.broader - 1.0);
		ground.albedo = mix(ground.albedo, rock.albedo, bare);
		ground.roughness = mix(ground.roughness, rock.arm.g, bare);
		ground.occlusion = mix(ground.occlusion, mix(1.0, rock.arm.r, 0.6 * ground.detail), bare);
		ground.crack *= 1.0 - bare;
		ground.emission *= 1.0 - bare;
		facing = normalize(mix(facing, normalize(smooth_facing + rock.bend), bare));
	}

	ALBEDO = ground.albedo;
	ROUGHNESS = ground.roughness;
	// The occlusion alone leaves a crack its highlight in Compatibility: towards
	// a low sun it would shine like metal.
	SPECULAR = 0.35 * mix(1.0, crack_shine, ground.crack);
	AO = ground.occlusion;
	AO_LIGHT_AFFECT = ground.crack;
	EMISSION = ground.emission;
	NORMAL = normalize((VIEW_MATRIX * vec4(facing, 0.0)).xyz);
}
