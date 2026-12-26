class_name ChunkReach
extends RefCounted
## Which chunks are how far from somebody, when all that is known of him is the
## chunk he is in.


## The chunk each of `places` (canonical) is in.
static func chunks_of(places: PackedVector3Array) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for place: Vector3 in places:
		found.append(TerrainSettings.chunk_at(place.x, place.z))
	return found


## The offsets of all chunks that are partly within `distance` m of somebody
## who is anywhere in the chunk at none, the nearest first.
static func offsets_within(distance: float) -> Array[Vector2i]:
	var most: int = ceili(distance / TerrainSettings.CHUNK_SIZE)
	var found: Array[Vector2i] = []
	for x: int in range(-most, most + 1):
		for z: int in range(-most, most + 1):
			if is_within(Vector2i(x, z), distance):
				found.append(Vector2i(x, z))
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.length_squared() < b.length_squared()
	)
	return found


## Whether the chunk at `offset` is among those.
static func is_within(offset: Vector2i, distance: float) -> bool:
	var between: Vector2i = (offset.abs() - Vector2i.ONE).max(Vector2i.ZERO)
	return Vector2(between).length() * TerrainSettings.CHUNK_SIZE < distance
