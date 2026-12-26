class_name TerrainTile
extends RefCounted
## One square of ground as it is seen: a flat grid that every tile shares,
## raised in the vertex shader (terrain_shape.gdshaderinc) by this tile's own
## heights (GroundHeights). It is no node: whole landscapes of tiles are one
## draw (GroundSheet), and this is what is known of one of them.

## Squares along each side.
const QUADS: int = 32
## Heights beyond each edge. The next bigger tile's surface at an edge takes
## one of its own steps, two of this tile's, to work out which way it faces.
const BORDER: int = 2
## Heights along each side of the texture.
const SIDE: int = QUADS + 1 + 2 * BORDER

## The canonical x and z it covers.
var area: Rect2
## Distance between two heights, m.
var spacing: float
var heights: PackedFloat32Array
## Where its heights are for the shader (GroundHeights).
var slot: int
## Everything of it that is drawn, skirt and all, canonical.
var box: AABB
## What a GroundSheet wants to know to draw it.
var floats: PackedFloat32Array
## Which parts of it keep the sun off something (ShadeJob), a bit for each.
var shading: int = ShadeJob.ALL


## The grid all tiles share: a vertex for every height, and round the edge a
## second one at y = 1, the foot of the skirt. Squares are split like the
## collision's (TerrainGenerator).
static func grid() -> ArrayMesh:
	var row: int = QUADS + 1
	var points: PackedVector3Array = []
	for z: int in row:
		for x: int in row:
			points.append(Vector3(x, 0.0, z))
	var indices: PackedInt32Array = []
	for z: int in QUADS:
		for x: int in QUADS:
			var at: int = z * row + x
			indices.append_array([at, at + 1, at + row, at + 1, at + row + 1, at + row])
	var edge: PackedInt32Array = []
	for along: int in QUADS:
		edge.append(along)
	for along: int in QUADS:
		edge.append(along * row + QUADS)
	for along: int in QUADS:
		edge.append(QUADS * row + QUADS - along)
	for along: int in QUADS:
		edge.append((QUADS - along) * row)
	var foot: int = points.size()
	for index: int in edge:
		points.append(points[index] + Vector3.UP)
	for along: int in edge.size():
		var next: int = (along + 1) % edge.size()
		indices.append_array([
			edge[along], foot + along, edge[next], edge[next], foot + along, foot + next,
		])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The unfinished heights of a tile that covers `area` (canonical x and z).
static func plan(generator: TerrainGenerator, area: Rect2) -> HeightJob:
	var spacing: float = area.size.x / QUADS
	return HeightJob.new(generator, SIDE, area.position - Vector2.ONE * BORDER * spacing, spacing)


## One part of a tile (ShadeJob.PARTS), without a skirt.
static func part_grid() -> ArrayMesh:
	var row: int = ShadeJob.QUADS + 1
	var points: PackedVector3Array = []
	var indices: PackedInt32Array = []
	for z: int in row:
		for x: int in row:
			points.append(Vector3(x, 0.0, z))
	for z: int in ShadeJob.QUADS:
		for x: int in ShadeJob.QUADS:
			var at: int = z * row + x
			indices.append_array([at, at + 1, at + row, at + 1, at + row + 1, at + row])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The tile that covers `in_area`. `raised` are the heights of a finished plan()
## for it, which lie in `in_slot`. `is_biggest`: no bigger tile ever takes over
## from it.
func _init(
	in_area: Rect2, raised: PackedFloat32Array, in_slot: int, streaming: GroundStreaming,
	is_biggest: bool
) -> void:
	area = in_area
	heights = raised
	slot = in_slot
	spacing = area.size.x / QUADS
	var values: Array = Array(heights)
	var skirt: float = spacing * streaming.skirt_spacings
	var lowest: float = values.min() - skirt - streaming.pad_clearance
	box = AABB(
		Vector3(area.position.x, lowest, area.position.y),
		Vector3(area.size.x, values.max() - lowest, area.size.y)
	)
	floats = GroundSheet.floats_of(area.position, Vector4(slot, spacing, 0.0, float(is_biggest)))


## The numbers for a GroundSheet of part_grid()s: those parts that shade.
func shading_floats() -> PackedFloat32Array:
	var found: PackedFloat32Array = PackedFloat32Array()
	for part: int in ShadeJob.PARTS * ShadeJob.PARTS:
		if shading & (1 << part):
			var own: Vector4 = Vector4(slot, spacing, part, floats[-1])
			found.append_array(GroundSheet.floats_of(area.position, own))
	return found
