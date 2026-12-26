extends AcreCase
## The fields round Cold Acre (cold_acre_fields.tscn), held to what the farm
## needs of them: the levelled yard, the ways and the shooting ground stay
## free, nothing rings, nobody stands out of reach on anything, and the low
## sun and the looks down into the farm go over all of it.

const FIELDS_LAID: SceneryArrangement = preload(
	"res://src/world/story/fields/cold_acre_fields.tres"
)
const LEVEL_RADIUS: float = 40.0
## All that may be walked into on the levelled ground, and no more than these:
## each stands against a wall of the farm or at the rim to the south and east.
const IN_THE_YARD: Array[StringName] = [
	&"baulk_stack", &"butt", &"cart_big", &"cart_small", &"hay_rack", &"trough",
]
const SPACING: float = 1.0
## A line is seen along while nothing comes nearer to it from below, m.
const UNDER_LINE: float = 0.25
const EYES: float = 1.62
const NEXT_MAN: float = 0.7
## What somebody can stand on is this wide, and either as low as an animal
## reaches or higher than anybody gets, m.
const FOOTING: float = 0.4
const IN_REACH: float = 1.25
const OUT_OF_REACH: float = 2.4
const BLOCKS: int = 6
## Ways in the farm's own frame, half as wide as the last number: to the
## north door, along the drag marks, round by the track, out again, down to
## where the shooters stand, and the smokes' and films' own.
const WAYS: Array[Array] = [
	[Vector2(24, -14.5), Vector2(9.5, -15), Vector2(9.5, -10.3), 2.0],
	[Vector2(-4, 2), Vector2(8, 14), Vector2(20, 25.5), Vector2(23.2, 26.8), 3.0],
	[Vector2(68, 2), Vector2(45, 14), Vector2(23.2, 26.8), 3.0],
	[Vector2(45, 14), Vector2(70, -1), Vector2(80, -11), Vector2(148, -30), 4.0],
	[Vector2(38, 3), Vector2(27, -14), 2.0],
	[Vector2(38, 6), Vector2(75, -5), Vector2(175, -5), 4.0],
	[Vector2(38, 6), Vector2(75, 30), Vector2(110, 60), Vector2(115, 63), 3.0],
	[Vector2(30, -25), Vector2(30, -25.1), 3.0],
]
const SHOOTING_GROUND: Rect2 = Rect2(45, -12, 77, 14)
## All that lies round it is laid at once and drawn in a few blocks.
const MOST_TRIANGLES: int = 165000

var place: SceneryPlace
var layout: SceneryLayout = load("res://src/world/scenery/story_scenery.tres")
## Of the place, put together once: every line is gone along step by step.
var solids: Array[ScenerySolid] = []


func before_each() -> void:
	await super()
	place = level.get_node(^"ColdAcreFields")
	solids = place.solids()


## Whether any solid that is higher than `over` (in the farm's frame, INF for
## none) comes nearer to `at` than `within`, as text, or "".
func _in_the_way(at: Vector2, within: float, over: float = -INF) -> String:
	for solid: ScenerySolid in solids:
		if _top(solid) <= over:
			continue
		if ScenerySpot.reaches(solid.at, solid.half, at, within - 0.01):
			return "%v reaches to %v" % [solid.at.origin, at]
	return ""


func _top(solid: ScenerySolid) -> float:
	var turn: Basis = solid.at.basis
	return solid.at.origin.y + (
		absf(turn.x.y) * solid.half.x + absf(turn.y.y) * solid.half.y + absf(turn.z.y) * solid.half.z
	)


## Of the ground at `at` (the farm's frame), in that frame.
func _ground(at: Vector2) -> float:
	return ground_at(at).y - MIDDLE.y


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x - MIDDLE.x, at.z - MIDDLE.z)


func _assert_free(points: Array, half: float, what: String) -> void:
	for index: int in points.size() - 1:
		var from: Vector2 = points[index]
		var steps: int = ceili(from.distance_to(points[index + 1]) / SPACING)
		for step: int in steps + 1:
			var at: Vector2 = from.lerp(points[index + 1], float(step) / maxi(steps, 1))
			var found: String = _in_the_way(at, half)
			if found != "":
				fail_test("%s: %s" % [what, found])
				return
	pass_test(what)


func _assert_seen_along(from: Vector3, to: Vector3, half: float, what: String) -> void:
	var steps: int = ceili(from.distance_to(to) / SPACING)
	for step: int in steps + 1:
		var at: Vector3 = from.lerp(to, float(step) / steps)
		if absf(at.x) > 130.0 or absf(at.z) > 130.0:
			continue
		var found: String = _in_the_way(Vector2(at.x, at.z), half, at.y - UNDER_LINE)
		if found != "":
			fail_test("%s: %s" % [what, found])
			return
	pass_test(what)


func test_the_levelled_yard_and_the_ways_are_free() -> void:
	var in_the_yard: Array[StringName] = []
	for piece: SceneryPiece in place.pieces():
		for solid: ScenerySolid in SceneryKit.solids(piece):
			if ScenerySpot.reaches(solid.at, solid.half, Vector2.ZERO, LEVEL_RADIUS - 0.01):
				in_the_yard.append(piece.module)
				break
	in_the_yard.sort_custom(func(a: StringName, b: StringName) -> bool: return str(a) < str(b))
	assert_eq(in_the_yard, IN_THE_YARD, "nothing else solid in the yard")
	for way: Array in WAYS:
		_assert_free(way.slice(0, -1), way[-1], "the way %s" % [way])
	for solid: ScenerySolid in solids:
		var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
		assert_false(SHOOTING_GROUND.has_point(at), "%v on the shooting ground" % at)


func test_whatever_the_valley_says_stays_free_does_here_too() -> void:
	for zone: SceneryKeepClear in layout.keep_clear:
		if zone.rule == SceneryKeepClear.Rule.NO_SEEDED:
			continue
		var points: Array[Vector2] = []
		for point: Vector3 in zone.points:
			points.append(_flat(point))
		match zone.shape:
			SceneryKeepClear.Shape.WAY:
				_assert_free(points, zone.half, zone.purpose)
			SceneryKeepClear.Shape.DISC:
				for point: Vector2 in points:
					assert_eq(_in_the_way(point, zone.half), "", zone.purpose)
			SceneryKeepClear.Shape.SIGHT:
				_assert_seen_along(
					Vector3(points[0].x, _ground(points[0]) + zone.points[0].y, points[0].y),
					Vector3(points[1].x, _ground(points[1]) + zone.points[1].y, points[1].y),
					zone.half, zone.purpose
				)


func test_the_men_the_legs_and_the_waking_places_are_free() -> void:
	var places: ChapterPlaces = layout.chapters[1]
	var legs: Array[Vector2] = [_flat(places.start[0])]
	for man: StringName in places.men:
		legs.append(_flat(places.at[man]))
		assert_eq(_in_the_way(legs[-1], layout.clear_of_man), "", man)
	_assert_free(legs, layout.clear_of_leg, "the legs")
	for index: int in range(1, legs.size() - 1):
		_assert_seen_along(
			Vector3(legs[index].x, _ground(legs[index]) + EYES, legs[index].y),
			Vector3(legs[index + 1].x, _ground(legs[index + 1]) + NEXT_MAN, legs[index + 1].y),
			SceneryClearing.SIGHT_HALF, "from %s to the next" % places.men[index - 1]
		)
	for wake: StoryWakePlace in places.wakes:
		for spot: Vector3 in wake.spots:
			assert_eq(_in_the_way(_flat(spot), layout.clear_of_wake), "", wake.id)


func test_nothing_rings_and_nobody_can_stand_out_of_reach() -> void:
	assert_gt(solids.size(), 100)
	for solid: ScenerySolid in solids:
		assert_ne(solid.surface.id, &"tin", "%v" % solid.at.origin)
		var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
		# Of a wall that goes up a slope: at its middle.
		var over: float = solid.at.origin.y + solid.half.y * solid.at.basis.y.y - _ground(at)
		if minf(solid.half.x, solid.half.z) * 2.0 < FOOTING or solid.at.basis.y.y < 0.8:
			continue
		if _goes_on_upward(solid):
			continue
		assert_true(
			over <= IN_REACH or over >= OUT_OF_REACH, "%v is %.2f m high" % [solid.at.origin, over]
		)


## Whether a wall goes on over all the length of this part of it: then there
## is nothing to stand on.
func _goes_on_upward(solid: ScenerySolid) -> bool:
	var is_long_in_x: bool = solid.half.x > solid.half.z
	for step: int in 9:
		var along: float = (step - 4) / 4.0 * 0.95
		var over: Vector3 = solid.at * Vector3(
			solid.half.x * along if is_long_in_x else 0.0, solid.half.y + 0.1,
			0.0 if is_long_in_x else solid.half.z * along
		)
		var is_covered: bool = false
		for other: ScenerySolid in solids:
			# Where two of them meet, either will do.
			var within: Vector3 = (other.at.affine_inverse() * over).abs() - Vector3.ONE * 0.02
			if within.x < other.half.x and within.y < other.half.y and within.z < other.half.z:
				is_covered = true
				break
		if not is_covered:
			return false
	return true


func test_it_stands_in_the_game_where_the_animals_map_has_it() -> void:
	var mapped: Node3D = autofree(Node3D.new())
	SiteNavBaking.add_fields(mapped, FIELDS_LAID, manager.generator, MIDDLE)
	var baked: Array[Transform3D] = _boxes(mapped)
	var live: Array[Transform3D] = _boxes(place)
	assert_eq(live.size(), baked.size())
	var furthest: float = 0.0
	for index: int in mini(live.size(), baked.size()):
		furthest = maxf(furthest, live[index].origin.distance_to(baked[index].origin))
	assert_lt(furthest, 0.005)


func _boxes(root: Node3D) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	for child: Node in root.get_children():
		var body: StaticBody3D = child as StaticBody3D
		if body != null:
			for holder: int in body.get_shape_owners():
				found.append(body.shape_owner_get_transform(holder))
	return found


func test_it_is_drawn_in_a_few_blocks_for_few_triangles() -> void:
	var triangles: int = 0
	for piece: SceneryPiece in place.pieces():
		var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
		for id: StringName in arrays:
			triangles += arrays[id][Mesh.ARRAY_INDEX].size() / 3
	gut.p("%d things, %d boxes, %d triangles" % [
		place.pieces().size(), solids.size(), triangles
	])
	assert_lt(triangles, MOST_TRIANGLES)
	assert_lte(place._in_blocks().size(), BLOCKS)
