extends GutTest
## Which tiles of drawn ground a viewer gets: they cover all there is to see
## once, neighbours fit, and none is swapped where anyone could tell.

const STREAMING: GroundStreaming = preload("res://src/world/default_ground_streaming.tres")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
## Where viewers stand, canonical x and z: the pad, its edge, a tile corner,
## open ground, and far out on both sides of the origin.
const EYES: Array[Vector2] = [
	Vector2(0, 0), Vector2(127.9, -40), Vector2(1024, 1024), Vector2(333.3, -871.2),
	Vector2(-2900.7, 1711.4),
]
## Steps of a walk, m.
const STRIDE: float = 7.3
const STEPS: int = 60
const HEADING: Vector2 = Vector2(0.8, -0.6)

var _tree: TileTree


func before_each() -> void:
	_tree = TileTree.new(STREAMING, TERRAIN.pad)


func test_every_place_in_view_is_covered_once() -> void:
	for eye: Vector2 in EYES:
		_assert_covers_once(_tree.best(eye, _tree.wanted(eye)), eye)


func test_all_that_is_drawn_is_wanted_now() -> void:
	for eye: Vector2 in EYES:
		var wanted: Dictionary[Vector3i, bool] = _tree.wanted(eye)
		var needed: Array[Vector3i] = []
		for key: Vector3i in wanted:
			if wanted[key]:
				needed.append(key)
		var best: Array[Vector3i] = _tree.best(eye, wanted)
		needed.sort()
		best.sort()
		assert_eq(best, needed)


func test_neighbours_are_at_most_one_size_apart() -> void:
	for eye: Vector2 in EYES:
		var drawn: Dictionary[Vector3i, bool] = _as_set(_tree.best(eye, _tree.wanted(eye)))
		for key: Vector3i in drawn:
			for outside: Vector2 in _points_beside(key):
				var other: Vector3i = _tile_at(outside, drawn)
				if other.z >= 0:
					assert_lte(absi(other.z - key.z), 1, "%s beside %s" % [key, other])


## A tile's far corner is the last to slide onto a bigger tile. Where that one
## lies beside it, it must have done so, and the bigger one not have begun.
func test_neighbours_of_different_size_have_the_same_shape_where_they_meet() -> void:
	for eye: Vector2 in EYES:
		# Up to this far, the tiles chosen for `eye` stay.
		for lean: Vector2 in [Vector2.ZERO, Vector2.LEFT, Vector2.DOWN, HEADING]:
			var seen_from: Vector2 = eye + lean * STREAMING.reselect_distance
			var drawn: Dictionary[Vector3i, bool] = _as_set(_tree.best(eye, _tree.wanted(eye)))
			for key: Vector3i in drawn:
				for outside: Vector2 in _points_beside(key):
					var other: Vector3i = _tile_at(outside, drawn)
					if other.z == key.z + 1:
						var away: float = seen_from.distance_to(outside)
						var over: float = _tree.side_of(other) * STREAMING.split_factor
						assert_gte(away, over - 1.0, "%s has become %s" % [key, other])
						assert_lte(
							away, 2.0 * over * STREAMING.morph_start_share, "%s is itself" % other
						)


func test_no_tile_lies_wholly_on_the_pad() -> void:
	for key: Vector3i in _tree.wanted(Vector2.ZERO):
		assert_false(TERRAIN.pad.encloses(_tree.area_of(key)), str(key))


func test_tiles_are_asked_for_before_they_are_needed() -> void:
	for eye: Vector2 in EYES:
		var there: Dictionary[Vector3i, bool] = _tree.wanted(eye)
		for turn: int in 8:
			var ahead: Vector2 = eye + (
				Vector2.from_angle(turn * TAU / 8.0) * (STREAMING.prefetch_distance - 0.1)
			)
			for key: Vector3i in _tree.best(ahead, _tree.wanted(ahead)):
				assert_true(there.has(key), "%s from %s to %s" % [key, eye, ahead])


func test_old_tiles_stay_until_all_that_replace_them_are_there() -> void:
	var eye: Vector2 = Vector2(300, 300)
	var there: Dictionary[Vector3i, bool] = _tree.wanted(eye)
	for step: int in STEPS:
		eye += HEADING * STRIDE
		# Nothing new has been made since the start.
		_assert_covers_once(_tree.best(eye, there), eye, STRIDE * (step + 1))


func test_a_missing_tile_leaves_no_overlap() -> void:
	var eye: Vector2 = Vector2(900, -900)
	var there: Dictionary[Vector3i, bool] = _tree.wanted(eye)
	var nearest: Vector3i = _tile_at(eye, _as_set(_tree.best(eye, there)))
	there.erase(nearest)
	var drawn: Array[Vector3i] = _tree.best(eye, there)
	assert_false(drawn.has(nearest))
	for at: int in drawn.size():
		for other: int in range(at + 1, drawn.size()):
			if _tree.area_of(drawn[at]).intersects(_tree.area_of(drawn[other])):
				fail_test("%s overlaps %s" % [drawn[at], drawn[other]])
	assert_eq(drawn.size() + 1, _tree.best(eye, _tree.wanted(eye)).size())


## Every place out to the edge of view (less `margin`) lies on just one tile.
func _assert_covers_once(tiles: Array[Vector3i], eye: Vector2, margin: float = 0.0) -> void:
	var drawn: Dictionary[Vector3i, bool] = _as_set(tiles)
	var wrong: int = 0
	var reach: float = STREAMING.view_distance - margin
	for turn: int in 48:
		var toward: Vector2 = Vector2.from_angle(turn * TAU / 48.0)
		var away: float = 1.0
		while away < reach:
			var at: Vector2 = eye + toward * away
			var count: int = _count_at(at, drawn)
			# A bigger tile may reach onto the pad; a smaller one is left out.
			if count > 1 or (count == 0 and not _is_on_whole_pad_tile(at)):
				wrong += 1
			away *= 1.07
	assert_eq(wrong, 0, "places not covered just once, seen from %s" % eye)


func _count_at(at: Vector2, drawn: Dictionary[Vector3i, bool]) -> int:
	var count: int = 0
	for size: int in STREAMING.tile_sizes:
		count += int(drawn.has(_key_at(at, size)))
	return count


func _tile_at(at: Vector2, drawn: Dictionary[Vector3i, bool]) -> Vector3i:
	for size: int in STREAMING.tile_sizes:
		if drawn.has(_key_at(at, size)):
			return _key_at(at, size)
	return Vector3i(0, 0, -1)


func _key_at(at: Vector2, size: int) -> Vector3i:
	var side: float = _tree.side_of(Vector3i(0, 0, size))
	return Vector3i(floori(at.x / side), floori(at.y / side), size)


## The pad may be left out in tiles of any size that fit into it.
func _is_on_whole_pad_tile(at: Vector2) -> bool:
	return TERRAIN.pad.encloses(_tree.area_of(_key_at(at, 0)))


## Points just outside a tile, all along its edges and at its corners.
func _points_beside(key: Vector3i) -> Array[Vector2]:
	var area: Rect2 = _tree.area_of(key).grow(0.01)
	var points: Array[Vector2] = []
	for along: float in [0.0, 0.25, 0.75, 1.0]:
		points.append(area.position + Vector2(area.size.x * along, 0.0))
		points.append(area.position + Vector2(area.size.x * along, area.size.y))
		points.append(area.position + Vector2(0.0, area.size.y * along))
		points.append(area.position + Vector2(area.size.x, area.size.y * along))
	return points


static func _as_set(keys: Array[Vector3i]) -> Dictionary[Vector3i, bool]:
	var found: Dictionary[Vector3i, bool] = {}
	for key: Vector3i in keys:
		found[key] = true
	return found
