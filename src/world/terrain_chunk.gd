class_name TerrainChunk
extends StaticBody3D
## One square of solid ground, 64 m each way with a height every metre: what
## feet, rounds and sight meet. Its place in its parent is canonical, so the
## parent stands at the canonical origin.
##
## It has no `surface` tag: what it is made of depends on how steep it is
## where it is struck (surface_at).

## Heights along each side: one at every metre, both edges included.
const SIDE: int = TerrainSettings.CHUNK_SIZE + 1

var coord: Vector2i

var _generator: TerrainGenerator


## The unfinished heights of chunk `at`.
static func plan(generator: TerrainGenerator, at: Vector2i) -> HeightJob:
	return HeightJob.new(generator, SIDE, Vector2(at * TerrainSettings.CHUNK_SIZE), 1.0)


## `heights` are those of a finished plan() for the same chunk.
func _init(generator: TerrainGenerator, at: Vector2i, heights: PackedFloat32Array) -> void:
	coord = at
	_generator = generator
	name = "Chunk_%d_%d" % [at.x, at.y]
	collision_layer = PhysicsLayers.WORLD
	collision_mask = 0
	var map: HeightMapShape3D = HeightMapShape3D.new()
	map.map_width = SIDE
	map.map_depth = SIDE
	map.map_data = heights
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = map
	add_child(holder)
	# A height map is centred on its body.
	var middle: Vector2 = (Vector2(at) + Vector2.ONE * 0.5) * TerrainSettings.CHUNK_SIZE
	position = Vector3(middle.x, 0.0, middle.y)


## What the ground is made of where it faces `normal` (a unit vector).
func surface_at(normal: Vector3) -> SurfaceMaterial:
	return _generator.surface_for(normal)
