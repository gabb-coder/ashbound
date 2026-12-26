extends SceneryCase
## What has to stay free of scenery is: held against the boxes themselves, and
## against the resources that say where people walk, wake and look, not
## against SceneryClearing. And everywhere else no piece of land is bare.

const Legs = preload("res://tests/support/valley_legs.gd")
## A line is looked at this often, m.
const SPACING: float = 1.0
## How wide a player is, and the room between the pad and the first thing, m.
const PLAYER: float = 0.5
const OFF_PAD: float = 6.0
const LATTICE: int = 8
## A place on the open land is let off where so much of what is near enough to
## serve it has to stay clear.
const TOO_CLEAR: float = 0.55

## The boxes of the world that is looked at, by where they are: [cell, index].
var _near: Dictionary[Vector2i, Array] = {}
var _sorted_for: SceneryPlan


func _boxes_near(plan: SceneryPlan, at: Vector2, within: float) -> Array:
	if plan != _sorted_for:
		_sort(plan)
	var found: Array = []
	var low: Vector2i = Vector2i(((at - Vector2.ONE * (within + 4.0)) / LATTICE).floor())
	var high: Vector2i = Vector2i(((at + Vector2.ONE * (within + 4.0)) / LATTICE).floor())
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			found.append_array(_near.get(Vector2i(x, z), []))
	return found


func _sort(plan: SceneryPlan) -> void:
	_sorted_for = plan
	_near.clear()
	for coord: Vector2i in coords():
		var cell: SceneryCell = plan.cell(coord)
		for index: int in cell.boxes.size():
			var at: Vector3 = cell.boxes[index].origin
			var key: Vector2i = Vector2i((Vector2(at.x, at.z) / LATTICE).floor())
			_near.get_or_add(key, []).append([cell, index])


## What of anything solid reaches nearer to `at` than `within`, as text, or "".
func _in_the_way(
	plan: SceneryPlan, at: Vector2, within: float, higher_than: float = -INF
) -> String:
	for one: Array in _boxes_near(plan, at, within):
		var cell: SceneryCell = one[0]
		if top(cell, one[1]) <= higher_than:
			continue
		if ScenerySpot.reaches(cell.boxes[one[1]], cell.halves[one[1]], at, within - 0.01):
			return "%v reaches to %v" % [cell.boxes[one[1]].origin, at]
	return ""


func _along(points: PackedVector3Array, visit: Callable) -> void:
	for index: int in points.size() - 1:
		var steps: int = ceili(points[index].distance_to(points[index + 1]) / SPACING)
		for step: int in steps + 1:
			visit.call(points[index].lerp(points[index + 1], float(step) / maxi(steps, 1)))


func _assert_way_is_free(
	plan: SceneryPlan, points: PackedVector3Array, half: float, what: String
) -> void:
	var found: Array[String] = []
	_along(points, func(at: Vector3) -> void:
		var way: String = _in_the_way(plan, Vector2(at.x, at.z), half)
		if way != "":
			found.append(way))
	assert_eq(found.slice(0, 2), [], what)


func _assert_sight_is_free(
	plan: SceneryPlan, from: Vector3, to: Vector3, half: float, what: String
) -> void:
	var found: Array[String] = []
	_along([from, to], func(at: Vector3) -> void:
		var way: String = _in_the_way(plan, Vector2(at.x, at.z), half, at.y - 0.25)
		if way != "":
			found.append(way))
	assert_eq(found.slice(0, 2), [], what)


func test_the_pad_the_roads_and_the_way_down_are_free() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var pad: Rect2 = TERRAIN.pad.grow(OFF_PAD)
		var found: Array[String] = []
		for coord: Vector2i in coords(Vector2i(-4, -5), Vector2i(4, 4)):
			var cell: SceneryCell = plan.cell(coord)
			for index: int in cell.boxes.size():
				var at: Vector3 = cell.boxes[index].origin
				if pad.has_point(Vector2(at.x, at.z)):
					found.append("%v" % at)
		assert_eq(found, [], "world %d" % of_seed)
		for road: PackedVector3Array in [
			PackedVector3Array([Vector3(128, 0, 20), Vector3(188, 0, 20)]),
			PackedVector3Array([Vector3(0, 0, 128), Vector3(0, 0, 188)]),
			PackedVector3Array([Vector3(-128, 0, 0), Vector3(-188, 0, 0)]),
			PackedVector3Array([Vector3(0, 0, -192), Vector3(0, 0, -252)]),
		]:
			_assert_way_is_free(plan, road, 5.0, "road %s of world %d" % [road, of_seed])
		_assert_way_is_free(
			plan, [Vector3(118, 0, 20), Vector3(140, 0, 20)], 6.0, "off the pad, %d" % of_seed
		)


func test_whatever_the_layouts_say_stays_free_does() -> void:
	for of_seed: int in [77, STORY_SEED]:
		var plan: SceneryPlan = plan_of(of_seed)
		for zone: SceneryKeepClear in plan.layout.keep_clear:
			var what: String = "%s, world %d" % [zone.purpose, of_seed]
			if zone.shape == SceneryKeepClear.Shape.WAY:
				_assert_way_is_free(plan, zone.points, zone.half, what)
			elif zone.shape == SceneryKeepClear.Shape.DISC:
				for point: Vector3 in zone.points:
					assert_eq(_in_the_way(plan, Vector2(point.x, point.z), zone.half), "", what)
			elif zone.shape == SceneryKeepClear.Shape.SIGHT:
				_assert_sight_is_free(
					plan, _over_ground(plan, zone.points[0]), _over_ground(plan, zone.points[1]),
					zone.half, what
				)
			else:
				var area: Rect2 = Rect2(
					Vector2(zone.points[0].x, zone.points[0].z), Vector2.ZERO
				).expand(Vector2(zone.points[1].x, zone.points[1].z))
				var found: Array[String] = []
				for coord: Vector2i in coords():
					var cell: SceneryCell = plan.cell(coord)
					for box: Transform3D in cell.boxes:
						var at: Vector2 = Vector2(box.origin.x, box.origin.z)
						if at.distance_to(at.clamp(area.position, area.end)) < zone.half + 0.01:
							found.append("%v" % box.origin)
				assert_eq(found.slice(0, 2), [], what)


func _over_ground(plan: SceneryPlan, at: Vector3) -> Vector3:
	return Vector3(at.x, plan.ground.ground_height(at.x, at.z) + at.y, at.z)


func test_nobody_is_put_down_in_or_beside_anything() -> void:
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var layout: SceneryLayout = plan.layout
	var count: int = 0
	for chapter: ChapterPlaces in layout.chapters:
		for spot: Vector3 in chapter.start:
			count += 1
			var at: Vector2 = Vector2(spot.x, spot.z)
			assert_eq(_in_the_way(plan, at, layout.clear_of_start), "", "start %v" % spot)
		for wake: StoryWakePlace in chapter.wakes:
			for spot: Vector3 in wake.spots:
				count += 1
				var at: Vector2 = Vector2(spot.x, spot.z)
				assert_eq(_in_the_way(plan, at, layout.clear_of_wake), "", "%s %v" % [wake.id, spot])
	assert_gt(count, 40)
	for of_seed: int in SEEDS:
		for index: int in GameState.MAX_PLAYERS:
			var spawn: Vector2 = Vector2(index * 2.0, 0.0)
			assert_eq(_in_the_way(plan_of(of_seed), spawn, PLAYER), "")


func test_the_way_from_man_to_man_is_free_and_each_sees_the_next() -> void:
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var seen: int = 0
	for chapter: ChapterPlaces in plan.layout.chapters:
		if chapter.men.is_empty():
			continue
		var legs: PackedVector3Array = [chapter.start[0]]
		for man: StringName in chapter.men:
			var at: Vector3 = chapter.at[man]
			legs.append(at)
			assert_eq(_in_the_way(plan, Vector2(at.x, at.z), 8.0), "", man)
			_assert_nothing_like_a_man(plan, Vector2(at.x, at.z), 25.0, man)
		_assert_way_is_free(plan, legs, 4.0, "the legs")
		for index: int in range(1, legs.size() - 1):
			seen += 1
			_assert_sight_is_free(
				plan, _over_ground(plan, Vector3(legs[index].x, 1.62, legs[index].z)),
				_over_ground(plan, Vector3(legs[index + 1].x, 0.7, legs[index + 1].z)),
				3.0, "%s to the next" % chapter.men[index - 1]
			)
	assert_gt(seen, 5)
	for line: String in Legs.LINES:
		var points: PackedVector3Array = PackedVector3Array()
		for point: Vector2 in Legs.LINES[line]:
			points.append(Vector3(point.x, 0.0, point.y))
		_assert_way_is_free(plan, points, 4.0, "the way %s" % line)


## A trunk is what can be taken for one.
func _assert_nothing_like_a_man(plan: SceneryPlan, at: Vector2, within: float, what: String) -> void:
	for coord: Vector2i in coords(
		TerrainSettings.chunk_at(at.x - within, at.y - within),
		TerrainSettings.chunk_at(at.x + within, at.y + within) + Vector2i.ONE
	):
		var trees: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, ScatterKit.TREES)
		for figure: StringName in trees:
			for index: int in range(0, trees[figure].size(), ScatterKit.FLOATS_EACH):
				var foot: Vector2 = Vector2(trees[figure][index + 3], trees[figure][index + 11])
				assert_gt(foot.distance_to(at), within, "%s near %s" % [figure, what])


## Plants come down the slope round a round place, and as far onto it as its
## layout says; solids do not.
func test_the_levelled_places_are_bare_and_nothing_solid_stands_round_them() -> void:
	var plan: SceneryPlan = plan_of(STORY_SEED)
	var levelled: SiteLayout = SITES
	for stamp: SiteStamp in levelled.stamps:
		for coord: Vector2i in coords(
			TerrainSettings.chunk_at(stamp.bounds().position.x, stamp.bounds().position.y),
			TerrainSettings.chunk_at(stamp.bounds().end.x, stamp.bounds().end.y) + Vector2i.ONE
		):
			for layer: StringName in ScatterKit.layers():
				var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, layer)
				for figure: StringName in found:
					for index: int in range(0, found[figure].size(), ScatterKit.FLOATS_EACH):
						var at: Vector2 = Vector2(found[figure][index + 3], found[figure][index + 11])
						var bare: float = stamp.outer_radius()
						if stamp.run == Vector2.ZERO and layer in ScatterKit.DRAWN_ONLY:
							bare = stamp.inner_radius - plan.layout.grown_in.get(stamp.id, 0.0)
						if at.distance_to(stamp.centre) < bare:
							fail_test("%s at %v on %s" % [figure, at, stamp.id])
							return
	assert_gt(levelled.stamps.size(), 0)


func test_nothing_loose_lies_where_feet_and_lids_go_in_the_yard() -> void:
	var plan: SceneryPlan = plan_of(77)
	var many: int = 0
	for coord: Vector2i in coords(Vector2i(-2, -3), Vector2i(2, 2)):
		for layer: StringName in ScatterKit.layers():
			var found: Dictionary[StringName, PackedFloat32Array] = plan.scatter(coord, layer)
			for figure: StringName in found:
				for index: int in range(0, found[figure].size(), ScatterKit.FLOATS_EACH):
					many += 1
					var floats: PackedFloat32Array = found[figure]
					var at: Vector2 = Vector2(floats[index + 3], floats[index + 11])
					var high: float = ScatterKit.BODY[figure].y * floats[index + 5]
					var is_ok: bool = at.distance_to(Vector2(1.0, 11.0)) > 1.9
					if Rect2(-26, -50, 56, 74).has_point(at):
						is_ok = is_ok and high <= 0.2001
					if Rect2(-4, -1, 12, 12).has_point(at) or Rect2(-16, 82, 26, 22).has_point(at):
						is_ok = is_ok and high <= 0.0501
					if not is_ok:
						fail_test("%s, %.2f m high, at %v" % [figure, high, at])
						return
	assert_gt(many, 1000)


func test_no_piece_of_open_land_is_bare() -> void:
	for of_seed: int in SEEDS:
		var plan: SceneryPlan = plan_of(of_seed)
		var bare: Array[String] = []
		var looked: int = 0
		var let_off: int = 0
		for x: int in range(-840, 600, LATTICE * 2):
			for z: int in range(-1080, 460, LATTICE * 2):
				var at: Vector2 = Vector2(x, z)
				if TERRAIN.pad.grow(OFF_PAD).has_point(at):
					continue
				looked += 1
				if _has_something_near(plan, at):
					continue
				if not _may_be_filled(plan, at, 3.0):
					let_off += 1
					continue
				if _clear_share(plan, at) > TOO_CLEAR:
					let_off += 1
				else:
					bare.append("%v" % at)
		gut.p("world %d: %d bare, %d let off of %d" % [of_seed, bare.size(), let_off, looked])
		assert_eq(bare.slice(0, 5), [], "world %d: %d of %d" % [of_seed, bare.size(), looked])
		assert_lt(let_off, looked / 10, "world %d" % of_seed)


func _has_something_near(plan: SceneryPlan, at: Vector2) -> bool:
	for one: Array in _boxes_near(plan, at, rules.nothing_bare_within):
		var cell: SceneryCell = one[0]
		var middle: Vector3 = cell.boxes[one[1]].origin
		if at.distance_to(Vector2(middle.x, middle.z)) > rules.nothing_bare_within + 1.0:
			continue
		if top(cell, one[1]) - plan.ground.ground_height(middle.x, middle.z) >= 0.9:
			return true
	return false


## How much of the land that is near enough to serve `at` nothing may stand on.
func _clear_share(plan: SceneryPlan, at: Vector2) -> float:
	var clear: int = 0
	var looked: int = 0
	for x: int in range(-32, 33, 8):
		for z: int in range(-32, 33, 8):
			var spot: Vector2 = at + Vector2(x, z)
			if spot.distance_to(at) > rules.nothing_bare_within:
				continue
			looked += 1
			clear += 0 if _may_be_filled(plan, spot, 3.0) else 1
	return float(clear) / looked


func _may_be_filled(plan: SceneryPlan, at: Vector2, room: float) -> bool:
	return plan.clearing.allows(
		at, room, plan.ground.height_at(at.x, at.y), 1.5,
		SceneryClearing.SOLID | SceneryClearing.SEEDED
	)
