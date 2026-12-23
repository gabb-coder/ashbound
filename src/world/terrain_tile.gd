class_name TerrainTile
extends MeshInstance3D
## One square of ground as it is seen: a flat grid that every tile shares,
## raised in the vertex shader (terrain_tile.gdshader) by this tile's own
## texture of heights. It can be given other ground at any time, which costs far
## less than a new node. Its place in its parent is canonical, so the parent
## stands at the canonical origin.

## Squares along each side.
const QUADS: int = 32
## Heights beyond each edge. The next bigger tile's surface at an edge takes
## one of its own steps, two of this tile's, to work out which way it faces.
const BORDER: int = 2
## Heights along each side of the texture.
const SIDE: int = QUADS + 1 + 2 * BORDER

## Distances (m) between which a tile that is never replaced would change: none
## anyone sees.
const NEVER: Vector2 = Vector2(1.0e9, 2.0e9)

const HEIGHT_MAP: StringName = &"height_map"
const SPACING: StringName = &"spacing"
const TILE_CORNER: StringName = &"tile_corner"
const MORPH_RANGE: StringName = &"morph_range"
const SKIRT_DEPTH: StringName = &"skirt_depth"

var _material: ShaderMaterial
var _height_map: ImageTexture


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


## `shared_grid` is a grid(), `ground` the look of the ground, with all that is
## the same for every tile.
func _init(shared_grid: Mesh, ground: ShaderMaterial) -> void:
	mesh = shared_grid
	_material = ground.duplicate()
	material_override = _material


## Makes this the tile that covers `area`. `heights` are those of a finished
## plan() for it. `is_biggest`: no bigger tile ever takes over from it.
func take(
	area: Rect2, heights: PackedFloat32Array, streaming: GroundStreaming, is_biggest: bool
) -> void:
	var image: Image = Image.create_from_data(
		SIDE, SIDE, false, Image.FORMAT_RF, heights.to_byte_array()
	)
	if _height_map == null:
		_height_map = ImageTexture.create_from_image(image)
		_material.set_shader_parameter(HEIGHT_MAP, _height_map)
	else:
		_height_map.update(image)
	var side: float = area.size.x
	var spacing: float = side / QUADS
	# The bigger tile takes over once its nearest point is this far away.
	var taken_over: float = 2.0 * side * streaming.split_factor
	var morph: Vector2 = Vector2(taken_over * streaming.morph_start_share, taken_over)
	var skirt: float = spacing * streaming.skirt_spacings
	_material.set_shader_parameter(SPACING, spacing)
	_material.set_shader_parameter(TILE_CORNER, area.position)
	_material.set_shader_parameter(MORPH_RANGE, NEVER if is_biggest else morph)
	_material.set_shader_parameter(SKIRT_DEPTH, skirt)
	position = Vector3(area.position.x, 0.0, area.position.y)
	var values: Array = Array(heights)
	var lowest: float = values.min() - skirt - streaming.pad_clearance
	custom_aabb = AABB(Vector3(0.0, lowest, 0.0), Vector3(side, values.max() - lowest, side))
