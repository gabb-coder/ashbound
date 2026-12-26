extends YardCase
## The middle of the yard is full and can still be fought in: there is cover
## all round it, much of it higher than a man, and no two pieces of it make a
## way too narrow for a pack. What stands outside the boundary is outside it.

const BEYOND: SceneryArrangement = preload("res://src/world/yard/yard_beyond.tres")
## What lies round the lanes, canonical: x and z of its corner, its size, m.
const MIDDLE: Rect2 = Rect2(-28, -56, 60, 82)
const LEAST_COVER: int = 16
const LEAST_HIGH: int = 10
const HIGH: float = 2.8
## Two pieces are one to a pack when they all but touch, or a way between, m.
const TOUCHING: float = 0.8
const WAY: float = 3.0
## Animals and players pass under what hangs so high, m.
const HEADROOM: float = 2.4
## Where a pack comes in and what it makes for, all in the open to it; and how
## much further than straight it may run there. A lone piece beside the lane is
## enough to send it round by its corner.
const COMES_IN: Array[Vector3] = [
	Vector3(-2, 0, -86), Vector3(3, 0, -86), Vector3(-2, 0, -91),
]
const MAKES_FOR: Array[Vector3] = [
	Vector3(-7, 0, -20), Vector3(-10, 0, -28), Vector3(-6, 0, -30), Vector3(-15, 0, -34),
]
const DETOUR: float = 1.03
## The boundary wall, and the one house of the ropeway that stands inside it.
const BOUNDARY: Rect2 = Rect2(-101, -161, 206, 270)
## Level by the terrain, and kept clear as a whole.
const PAD: Rect2 = Rect2(-128, -192, 256, 320)
const INSIDE: String = "N1 the ropeway"


func test_there_is_cover_all_round_the_middle() -> void:
	var quarters: Dictionary[Vector2i, int] = {}
	var high: int = 0
	var pieces: Array[ScenerySolid] = _in_the_middle()
	for solid: ScenerySolid in pieces:
		var at: Vector3 = solid.at.origin
		var quarter: Vector2i = Vector2i(signi(roundi(at.x)), signi(roundi(at.z + 15.0)))
		quarters[quarter] = quarters.get(quarter, 0) + 1
		high += 1 if span(solid).y >= HIGH else 0
	gut.p("%d pieces in the middle, %d of them high" % [pieces.size(), high])
	assert_gte(pieces.size(), LEAST_COVER)
	assert_gte(high, LEAST_HIGH)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			assert_gte(quarters.get(Vector2i(x, z), 0), 3, "round %d, %d" % [x, z])


func test_every_way_between_two_pieces_is_wide_enough_for_a_pack() -> void:
	var pieces: Array[ScenerySolid] = _in_the_middle()
	for first: int in pieces.size():
		for second: int in range(first + 1, pieces.size()):
			var gap: float = _gap(outline(pieces[first]), outline(pieces[second]))
			assert_true(gap < TOUCHING or gap >= WAY, "%.2f m between %s and %s" % [
				gap, pieces[first].at.origin, pieces[second].at.origin
			])


func test_a_pack_runs_straight_down_the_lane() -> void:
	for from: Vector3 in COMES_IN:
		for to: Vector3 in MAKES_FOR:
			assert_lt(way_length(from, to), from.distance_to(to) * DETOUR, "%s to %s" % [from, to])


func test_what_stands_outside_stands_outside() -> void:
	assert_gt(BEYOND.entries.size(), 20)
	for entry: Resource in BEYOND.entries:
		if not entry.resource_name.begins_with(INSIDE):
			var stands: Vector3 = entry.at
			var at: Vector2 = Vector2(stands.x, stands.z)
			assert_false(BOUNDARY.has_point(at), "%s at %s" % [entry.resource_name, at])


func test_nothing_of_the_open_land_comes_up_through_it() -> void:
	var rules: SceneryRules = load("res://src/world/scenery/default_scenery_rules.tres")
	for entry: Resource in BEYOND.entries:
		var at: Vector2 = Vector2(entry.at.x, entry.at.z)
		if not PAD.has_point(at) and SceneryKit.solids(entry.pieces(0.0)[0]).size() > 0:
			assert_true(rules.yard_clear.any(func(zone: SceneryKeepClear) -> bool:
				return zone.touches(at, 0.0)
			), "%s at %s is kept clear" % [entry.resource_name, at])


## What stands on the ground there and is no part of the level's own course.
func _in_the_middle() -> Array[ScenerySolid]:
	var found: Array[ScenerySolid] = []
	for solid: ScenerySolid in solids():
		var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
		if MIDDLE.has_point(at) and span(solid).x < HEADROOM:
			found.append(solid)
	return found


static func _gap(one: PackedVector2Array, other: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polygons(one, other).is_empty():
		return 0.0
	var least: float = INF
	for a: int in one.size():
		for b: int in other.size():
			var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
				one[a], one[(a + 1) % one.size()], other[b], other[(b + 1) % other.size()]
			)
			least = minf(least, near[0].distance_to(near[1]))
	return least
