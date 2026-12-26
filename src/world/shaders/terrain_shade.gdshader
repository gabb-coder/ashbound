shader_type spatial;
render_mode cull_disabled;
// What keeps the sun off the ground of the open world: those parts of its tiles
// that are turned away from the sun (ShadeJob). Drawn into the shadow maps and
// nowhere else, from both faces: the sun looks at them from behind.
//
// The mesh is one part of a tile without a skirt; INSTANCE_CUSTOM.z says which.

#include "res://src/world/shaders/terrain_shape.gdshaderinc"

/** Parts along each side of a tile, and squares along each side of a part. Set by TerrainView. */
uniform int parts = 4;
uniform int part_quads = 8;

void vertex() {
	int part = int(round(INSTANCE_CUSTOM.z));
	ivec2 at = ivec2(round(VERTEX.xz)) + ivec2(part % parts, part / parts) * part_quads;
	TileShape shape = tile_shape(at, INSTANCE_CUSTOM, MODEL_MATRIX);
	VERTEX = vec3(float(at.x) * INSTANCE_CUSTOM.y, shape.height, float(at.y) * INSTANCE_CUSTOM.y);
}
