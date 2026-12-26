class_name TerrainChunk
extends StaticBody3D
## One square of solid ground, 64 m each way with a height every metre: what
## feet, rounds and sight meet. Its place in its parent is canonical, so the
## parent stands at the canonical origin.
##
## What stands on it is solid through bodies of its own under it, one for each
## surface, so all of it comes and goes with the ground.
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
	position = middle_of(at)


## Where the body of chunk `at` stands, canonical: a height map is centred on
## its body.
static func middle_of(at: Vector2i) -> Vector3:
	var middle: Vector2 = (Vector2(at) + Vector2.ONE * 0.5) * TerrainSettings.CHUNK_SIZE
	return Vector3(middle.x, 0.0, middle.y)


## Takes the bodies of what stands on it, made for middle_of(). Before it is in
## the tree, or it would be there without them for a moment.
func stand(bodies: Array[StaticBody3D]) -> void:
	for body: StaticBody3D in bodies:
		add_child(body)


## What the ground is made of where it faces `normal` (a unit vector).
func surface_at(normal: Vector3) -> SurfaceMaterial:
	return _generator.surface_for(normal)
