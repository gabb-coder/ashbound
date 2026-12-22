extends GutTest
## Which chunks a set of players needs, worked out from their places alone.

const SETTINGS: TerrainSettings = GroundFixtures.SETTINGS
const CHUNK: int = GroundFixtures.CHUNK
## Open ground, far from the pad.
const FAR: Vector2i = Vector2i(12, -9)


## The middle of chunk `coord`, moved by `offset` m.
func _in(coord: Vector2i, offset: Vector3 = Vector3.ZERO) -> Vector3:
	return Vector3((coord.x + 0.5) * CHUNK, 0.0, (coord.y + 0.5) * CHUNK) + offset


func test_a_player_needs_the_block_round_its_own_chunk() -> void:
	var wanted: Array[Vector2i] = ChunkRing.wanted([_in(FAR)], 1, SETTINGS)
	assert_eq(wanted.size(), 9)
	for z: int in [-1, 0, 1]:
		for x: int in [-1, 0, 1]:
			assert_has(wanted, FAR + Vector2i(x, z))


func test_the_nearest_ground_comes_first() -> void:
	var player: Vector3 = _in(FAR, Vector3(20.0, 0.0, 10.0))
	var wanted: Array[Vector2i] = ChunkRing.wanted([player], 1, SETTINGS)
	assert_eq(wanted.slice(0, 3), [
		FAR, FAR + Vector2i.RIGHT, FAR + Vector2i.DOWN,
	] as Array[Vector2i], "its own, then the two whose edges are nearest")
	var last: float = 0.0
	for coord: Vector2i in wanted:
		var away: float = ChunkRing.distance_to(coord, player)
		assert_gte(away, last)
		last = away


func test_every_player_gets_its_own_chunk_before_anyone_gets_a_neighbour() -> void:
	var players: PackedVector3Array = [
		_in(FAR), _in(Vector2i(-20, 3)), _in(Vector2i(40, 40)), _in(Vector2i(5, 60)),
	]
	var wanted: Array[Vector2i] = ChunkRing.wanted(players, 1, SETTINGS)
	assert_eq(wanted.size(), 4 * 9)
	assert_eq(wanted.slice(0, 4), [
		FAR, Vector2i(-20, 3), Vector2i(40, 40), Vector2i(5, 60),
	] as Array[Vector2i], "in the order the players came in")


func test_players_close_together_share_ground() -> void:
	var players: PackedVector3Array = [_in(FAR), _in(FAR + Vector2i.RIGHT)]
	assert_eq(ChunkRing.wanted(players, 1, SETTINGS).size(), 12)


func test_the_pad_is_never_wanted() -> void:
	assert_eq(ChunkRing.wanted([Vector3.ZERO], 1, SETTINGS).size(), 0, "the middle of the pad")
	var edge: Vector3 = Vector3(SETTINGS.pad.end.x - 1.0, 0.0, 0.0)
	var wanted: Array[Vector2i] = ChunkRing.wanted([edge], 1, SETTINGS)
	assert_eq(wanted.size(), 3, "at its edge only the ground beyond")
	for coord: Vector2i in wanted:
		assert_false(SETTINGS.is_pad(coord))


func test_nobody_needs_nothing() -> void:
	assert_eq(ChunkRing.wanted([], 1, SETTINGS).size(), 0)
	assert_false(ChunkRing.keeps(FAR, [], 2))


func test_ground_is_kept_a_chunk_longer_than_it_is_asked_for() -> void:
	var players: PackedVector3Array = [_in(Vector2i(-30, 0)), _in(FAR)]
	assert_true(ChunkRing.keeps(FAR + Vector2i(2, -2), players, 2))
	assert_false(ChunkRing.keeps(FAR + Vector2i(3, 0), players, 2))
	var streaming: GroundStreaming = load("res://src/world/default_ground_streaming.tres")
	assert_gt(streaming.unload_ring, streaming.load_ring)


func test_distance_is_to_the_edge_and_nothing_inside() -> void:
	assert_eq(ChunkRing.distance_to(FAR, _in(FAR)), 0.0)
	var beside: Vector3 = _in(FAR, Vector3(CHUNK * 0.5 + 7.0, 100.0, 0.0))
	assert_almost_eq(ChunkRing.distance_to(FAR, beside), 7.0, 0.001, "height does not count")
	var corner: Vector3 = _in(FAR, Vector3(CHUNK * 0.5 + 3.0, 0.0, CHUNK * 0.5 + 4.0))
	assert_almost_eq(ChunkRing.distance_to(FAR, corner), 5.0, 0.001)
