// How a tile of the open world's ground is raised: for what is seen
// (terrain_tile) and for what only keeps the sun off (terrain_shade), which
// have to agree to the last bit.
//
// The mesh is a square of whole numbers in x and z, one for each height. All
// tiles are instances of it (GroundSheet), and INSTANCE_CUSTOM says of each:
// x where its heights are (GroundHeights), y metres between them, z which part
// of the tile it is, w 1 for a tile that no bigger one ever takes over from.

global uniform vec3 world_origin_offset;
/** Where the viewer is, scene x and z, m. The shadow pass draws from a camera of its own, so CAMERA_POSITION_WORLD will not do. */
global uniform vec2 terrain_eye;

group_uniforms world;
/** The level's own ground: lowest and highest canonical x and z, m. Set by TerrainView. */
uniform vec4 pad = vec4(0.0);
/** How far tiles pass under the level's own ground, m. Set by TerrainView. */
uniform float pad_clearance = 0.5;

group_uniforms tiles;
/** Heights of all tiles, m, four tiles to a layer. Set by TerrainView, like all below. */
uniform sampler2DArray height_maps : filter_nearest, repeat_disable;
/** Heights along each side of a tile there, and how many of them lie beyond each edge. */
uniform int heights_side = 37;
uniform int edge_heights = 2;
/** Distances from the viewer between which the ground slides onto the next bigger tile's, in distances between two heights. */
uniform vec2 morph_spacings = vec2(114.0, 128.0);
/** Depth of the skirt, in distances between two heights. */
uniform float skirt_spacings = 2.0;

struct TileShape {
	float height;
	// Rise of the ground toward +x and +z, m per m.
	vec2 rise;
	// Canonical x and z.
	vec2 canonical;
};

float height_at(ivec2 at, int slot) {
	ivec2 corner = ivec2(slot & 1, (slot >> 1) & 1) * heights_side;
	return texelFetch(height_maps, ivec3(corner + at + ivec2(edge_heights), slot >> 2), 0).r;
}

vec2 rise_at(ivec2 at, int reach, int slot, float spacing) {
	ivec2 east = ivec2(reach, 0);
	ivec2 south = ivec2(0, reach);
	return vec2(
		height_at(at + east, slot) - height_at(at - east, slot),
		height_at(at + south, slot) - height_at(at - south, slot)
	) / (2.0 * float(reach) * spacing);
}

// The ground at the height `at` of the tile that `own` tells of and that
// `placed` puts in the scene.
TileShape tile_shape(ivec2 at, vec4 own, mat4 placed) {
	int slot = int(round(own.x));
	float spacing = own.y;
	TileShape shape;
	shape.height = height_at(at, slot);
	shape.rise = rise_at(at, 1, slot, spacing);
	vec2 scene_xz = (placed * vec4(float(at.x) * spacing, 0.0, float(at.y) * spacing, 1.0)).xz;
	vec2 morph_range = morph_spacings * spacing;
	float morph = own.w > 0.5 ? 0.0 : smoothstep(morph_range.x, morph_range.y, distance(scene_xz, terrain_eye));
	if (morph > 0.0) {
		// The bigger tile has every other vertex, and splits its squares from
		// (x + 1, z) to (x, z + 1) as this one does. A vertex it lacks lies half
		// way between two that it has.
		ivec2 between = ivec2(at.x & 1, -(at.y & 1));
		ivec2 one = at + between;
		ivec2 other = at - between;
		shape.height = mix(shape.height, 0.5 * (height_at(one, slot) + height_at(other, slot)), morph);
		shape.rise = mix(shape.rise, 0.5 * (rise_at(one, 2, slot, spacing) + rise_at(other, 2, slot, spacing)), morph);
	}
	// Pass under the level's own ground, but meet it at its edge. Heights stand
	// on whole metres, so rounding takes nothing but the floats' own error.
	shape.canonical = round(scene_xz + world_origin_offset.xz);
	if (all(greaterThan(shape.canonical, pad.xy)) && all(lessThan(shape.canonical, pad.zw))) {
		shape.height -= pad_clearance;
	}
	return shape;
}
