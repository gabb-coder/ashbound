// Exact noise on a floating origin, shared by the world shaders.
//
// The scene-space position (small, from the varying) and the integer origin
// offset (global uniform world_origin_offset) are kept apart: a lattice cell's
// index is the offset's cell plus the local cell, both whole numbers, so cells
// stay exact up to about 16 000 km from the canonical origin and the pattern
// never jumps when WorldOrigin shifts. Cell sizes must be whole metres.

uvec2 pcg2d(uvec2 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return v;
}

vec2 hash22(ivec2 cell) {
	return vec2(pcg2d(uvec2(cell))) * (1.0 / 4294967296.0);
}

// Lattice cell and fraction of the canonical position, exact for whole-metre cells.
void lattice(vec2 local_xz, vec2 offset_xz, float cell_m, out ivec2 cell, out vec2 f) {
	vec2 offset_cell = floor(offset_xz / cell_m);
	vec2 offset_rest = offset_xz - offset_cell * cell_m;
	vec2 q = (local_xz + offset_rest) / cell_m;
	vec2 q_cell = floor(q);
	cell = ivec2(offset_cell + q_cell);
	f = q - q_cell;
}

float lattice_noise(vec2 local_xz, vec2 offset_xz, float cell_m, int seed) {
	ivec2 c;
	vec2 f;
	lattice(local_xz, offset_xz, cell_m, c, f);
	c += ivec2(seed * 7919, seed * 104729);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash22(c).x;
	float b = hash22(c + ivec2(1, 0)).x;
	float d = hash22(c + ivec2(0, 1)).x;
	float e = hash22(c + ivec2(1, 1)).x;
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

// Two independent value noises on one lattice, from both halves of each hash:
// half the hashing of two lattice_noise calls.
vec2 lattice_noise2(vec2 local_xz, vec2 offset_xz, float cell_m, int seed) {
	ivec2 c;
	vec2 f;
	lattice(local_xz, offset_xz, cell_m, c, f);
	c += ivec2(seed * 7919, seed * 104729);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 a = hash22(c);
	vec2 b = hash22(c + ivec2(1, 0));
	vec2 d = hash22(c + ivec2(0, 1));
	vec2 e = hash22(c + ivec2(1, 1));
	return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}

// Distance to the nearest crack (Voronoi border), in cells, and a random value
// for the cell it borders.
vec2 crack_field(vec2 local_xz, vec2 offset_xz, float cell_m, vec2 warp) {
	ivec2 cell;
	vec2 f;
	lattice(local_xz, offset_xz, cell_m, cell, f);
	// Warp, then find the cell again, so the searches below stay centred on the
	// point actually looked up (an unwarped centre misses near sites and breaks
	// the cracks along straight lattice lines).
	f += warp;
	vec2 warped_cell = floor(f);
	cell += ivec2(warped_cell);
	f -= warped_cell;
	vec2 nearest_offset = vec2(0.0);
	ivec2 nearest_cell = cell;
	float nearest = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 n = ivec2(x, y);
			vec2 offset = vec2(n) + hash22(cell + n) - f;
			float d2 = dot(offset, offset);
			if (d2 < nearest) {
				nearest = d2;
				nearest_offset = offset;
				nearest_cell = cell + n;
			}
		}
	}
	float border = 8.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			ivec2 n = ivec2(x, y);
			vec2 offset = vec2(n) + hash22(cell + n) - f;
			vec2 between = offset - nearest_offset;
			if (dot(between, between) > 0.00001) {
				border = min(border, dot(0.5 * (nearest_offset + offset), normalize(between)));
			}
		}
	}
	return vec2(border, hash22(nearest_cell + ivec2(31, 17)).y);
}
