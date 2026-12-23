class_name ChunkRing
extends RefCounted
## Which chunks of ground a set of players needs. Players are given by where
## they are (canonical), chunks by their coordinates
## (TerrainSettings.chunk_at).


## Every chunk within `ring` chunks of the one any player is in, nearest
## first, and for chunks equally near those of the earlier player first. The
## pad is left out: its ground is part of the level.
static func wanted(
	players: PackedVector3Array, ring: int, settings: TerrainSettings
) -> Array[Vector2i]:
	var nearest: Dictionary[Vector2i, float] = {}
	for player: Vector3 in players:
		var at: Vector2i = TerrainSettings.chunk_at(player.x, player.z)
		for z: int in range(at.y - ring, at.y + ring + 1):
			for x: int in range(at.x - ring, at.x + ring + 1):
				var coord: Vector2i = Vector2i(x, z)
				if settings.is_pad(coord):
					continue
				var away: float = distance_to(coord, player)
				nearest[coord] = minf(nearest.get(coord, INF), away)
	var found: Array[Vector2i] = nearest.keys()
	var order: Dictionary[Vector2i, int] = {}
	for index: int in found.size():
		order[found[index]] = index
	found.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			if nearest[a] == nearest[b]:
				return order[a] < order[b]
			return nearest[a] < nearest[b]
	)
	return found


## Whether `coord` is within `ring` chunks of the one any player is in.
static func keeps(coord: Vector2i, players: PackedVector3Array, ring: int) -> bool:
	for player: Vector3 in players:
		var apart: Vector2i = (coord - TerrainSettings.chunk_at(player.x, player.z)).abs()
		if maxi(apart.x, apart.y) <= ring:
			return true
	return false


## How far `point` is from chunk `coord` across the ground, m; 0 inside it.
static func distance_to(coord: Vector2i, point: Vector3) -> float:
	var low: Vector2 = Vector2(coord * TerrainSettings.CHUNK_SIZE)
	var flat: Vector2 = Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(low, low + Vector2.ONE * TerrainSettings.CHUNK_SIZE))
