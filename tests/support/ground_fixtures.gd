class_name GroundFixtures
extends RefCounted
## Pieces of the generated ground as collision, for tests.

const SETTINGS: TerrainSettings = preload("res://src/world/default_terrain.tres")
const CHUNK: int = TerrainSettings.CHUNK_SIZE


static func ground(ground_seed: int = 77) -> TerrainGenerator:
	return TerrainGenerator.new(SETTINGS, ground_seed)


## Heights at every whole metre of the square of `size` m whose lowest
## corner is `corner` (canonical).
static func heights(from: TerrainGenerator, corner: Vector2i, size: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize((size + 1) * (size + 1))
	return from.fill_rows(out, size + 1, 0, size + 1, Vector2(corner), 1.0)


## That square as a height map, as the game collides with ground. Stands at
## its canonical place: move it for an origin elsewhere.
static func height_map(from: TerrainGenerator, corner: Vector2i, size: int) -> StaticBody3D:
	var map: HeightMapShape3D = HeightMapShape3D.new()
	map.map_width = size + 1
	map.map_depth = size + 1
	map.map_data = heights(from, corner, size)
	var body: StaticBody3D = _body(map)
	# A height map is centred on its body.
	body.position = Vector3(corner.x + size * 0.5, 0.0, corner.y + size * 0.5)
	return body


## The same ground as a mesh, whose triangles the engine tests one by one.
static func mesh(from: TerrainGenerator, corner: Vector2i, size: int) -> StaticBody3D:
	var side: int = size + 1
	var high: PackedFloat32Array = heights(from, corner, size)
	var faces: PackedVector3Array = PackedVector3Array()
	for z: int in size:
		for x: int in size:
			for at: Vector2i in [
				Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1),
				Vector2i(x + 1, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1),
			]:
				faces.append(Vector3(corner.x + at.x, high[at.y * side + at.x], corner.y + at.y))
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return _body(shape)


static func _body(shape: Shape3D) -> StaticBody3D:
	var holder: CollisionShape3D = CollisionShape3D.new()
	holder.shape = shape
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = PhysicsLayers.WORLD
	body.collision_mask = 0
	body.set_meta(SurfaceMaterial.META_KEY, SETTINGS.soil)
	body.add_child(holder)
	return body
