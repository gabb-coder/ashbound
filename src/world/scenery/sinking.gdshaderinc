// How a thing that is on its way in or out stands: a single one is smaller,
// about its own foot. What is one block of a whole (SceneryBlocks, LineBlocks)
// keeps its size and goes down into the ground with all of it: were each block
// to shrink about its own foot, sky would show between the rows of a wall.

/** Where `corner` of an instance stands with `left` (0 to 1) of it to be seen. `whole_m`: how high the whole is that it belongs to, metres; 0 = it is one by itself. */
vec3 sunk(vec3 corner, float left, float whole_m, mat3 frame) {
	if (left <= 0.0 || left >= 1.0 || whole_m <= 0.0) {
		return corner * left;
	}
	return corner - inverse(frame) * vec3(0.0, (1.0 - left) * whole_m, 0.0);
}
