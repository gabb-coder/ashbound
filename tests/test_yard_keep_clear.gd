extends YardCase
## What stands in the works yard keeps off everything that has to stay open:
## the ways in and out, the places somebody is put down, the lines
## somebody looks along. And each solid of it is what the rules allow.

const PLAYER_ROOM: float = 0.5
const SLOTS: Array[Vector3] = [
	Vector3.ZERO, Vector3(2.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0),
]
## High Ear's eyes (test_story_valley.gd), canonical, and what they look for:
## the seven vents and the arch.
const HIGH_EAR: Vector3 = Vector3(460.0, 30.62, -920.0)
const OVER_VENT: Vector3 = Vector3(0.0, 0.6, 0.0)
const UNDER_ARCH: Vector3 = Vector3(0.0, 2.0, -72.0)
## Of those the yard's own blocks leave these four in sight.
const SEEN: Array[Vector3] = [
	Vector3(15.0, 0.6, -3.0), Vector3(1.0, 0.6, 11.0), Vector3(-20.0, 0.6, -38.0), UNDER_ARCH,
]
## How wide a line of sight is to either side, and how far under it everything
## stays, m.
const SIGHT_HALF: float = 3.0
const SIGHT_CLEAR: float = 0.3
## Solid from this high up; as high as that and no higher where somebody can
## get up; and nothing whole ends between that and this, m.
const LEAST_SOLID: float = 0.5
## Nobody and nothing gets as high as this, m: what has its underside there,
## on the arch's own head, stands in nobody's way.
const OVERHEAD: float = 12.0
const LOOSE: float = 1.2
const WHOLE: float = 2.8
## Nothing that could be taken for somebody stands this near to one, m.
const ALONE: float = 25.0
const MEN: Array[Vector2] = [Vector2(0, -10), Vector2(4, -20), Vector2(-4, -28)]
## A wall goes on for no longer than this without a gap of GAP, m.
const LONGEST_RUN: float = 25.1
const GAP: float = 3.0

var _chapter: ChapterPlaces = load("res://src/story/content/ch1/places.tres")


func test_nothing_solid_stands_where_it_has_to_be_clear() -> void:
	var areas: Array[Array] = YardKeepClear.areas()
	var in_the_way: PackedStringArray = PackedStringArray()
	for solid: ScenerySolid in solids():
		if span(solid).x > OVERHEAD:
			continue
		for area: Array in areas:
			if not Geometry2D.intersect_polygons(outline(solid), area[1]).is_empty():
				in_the_way.append("%s: %s" % [_name(solid), area[0]])
	assert_eq(in_the_way, PackedStringArray())


func test_everyone_has_room_where_he_is_put_down() -> void:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var room: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = PLAYER_ROOM
	room.shape = body
	var spots: Array[Vector3] = SLOTS.duplicate()
	spots.append_array(_chapter.start)
	for wake: StoryWakePlace in _chapter.wakes:
		spots.append_array(wake.spots)
	assert_gt(spots.size(), 8)
	for spot: Vector3 in spots:
		room.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (body.height * 0.5 + 0.1))
		assert_eq(space.intersect_shape(room).size(), 0, "room at %s" % spot)


func test_high_ear_goes_on_seeing_what_it_sees() -> void:
	var over: PackedStringArray = PackedStringArray()
	var targets: Array[Vector3] = [UNDER_ARCH]
	for vent: Vector3 in VENTS:
		targets.append(vent + OVER_VENT)
	for target: Vector3 in targets:
		var from: Vector2 = Vector2(target.x, target.z)
		var along: Vector2 = Vector2(HIGH_EAR.x, HIGH_EAR.z) - from
		var strip: PackedVector2Array = YardKeepClear.strip([from, from + along], SIGHT_HALF)
		for solid: ScenerySolid in solids():
			var nearest: float = INF
			var farthest: float = -INF
			for part: PackedVector2Array in Geometry2D.intersect_polygons(outline(solid), strip):
				for corner: Vector2 in part:
					var share: float = (corner - from).dot(along) / along.length_squared()
					nearest = minf(nearest, share)
					farthest = maxf(farthest, share)
			var line: float = lerpf(target.y, HIGH_EAR.y, nearest) - SIGHT_CLEAR
			# It may also pass under what is up on a stack or on the arch.
			var over_line: float = lerpf(target.y, HIGH_EAR.y, farthest) + SIGHT_CLEAR
			if is_finite(nearest) and span(solid).y > line and span(solid).x < over_line:
				over.append("%s is over the line to %s" % [_name(solid), target])
	assert_eq(over, PackedStringArray())
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for target: Vector3 in SEEN:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			target, HIGH_EAR, PhysicsLayers.WORLD
		))
		assert_eq(hit, {}, "%s is in sight" % target)


func test_each_solid_is_low_enough_to_reach_or_too_high_to_climb() -> void:
	var all: Array[ScenerySolid] = solids()
	var wrong: PackedStringArray = PackedStringArray()
	for solid: ScenerySolid in all:
		var up: Vector2 = span(solid)
		# What bears on another is a part of it: a lintel, a step of a heap.
		# And an animal walks up on a heap as he does.
		var is_loose: bool = up.y < WHOLE - 0.01 and not _is_part(solid, all)
		var top: Vector3 = Vector3(solid.at.origin.x, up.y, solid.at.origin.z)
		if is_loose and top.distance_to(baker.closest_point(top)) > 0.5:
			if up.y < LEAST_SOLID or up.y > LOOSE:
				wrong.append("%s ends %.2f m up" % [_name(solid), up.y])
	assert_eq(wrong, PackedStringArray())


func test_nothing_could_be_taken_for_a_standing_man() -> void:
	for solid: ScenerySolid in solids():
		var up: Vector2 = span(solid)
		var across: float = minf(solid.half.x, solid.half.z) * 2.0
		if up.x > 0.5 or up.y < 1.2 or up.y > 3.0 or maxf(solid.half.x, solid.half.z) > 0.4:
			continue
		for man: Vector2 in MEN:
			var at: Vector2 = Vector2(solid.at.origin.x, solid.at.origin.z)
			assert_gt(at.distance_to(man), ALONE, "%s, %.1f m across" % [_name(solid), across])


func test_every_solid_says_what_it_is_made_of() -> void:
	var names: Dictionary[StringName, int] = {}
	for solid: ScenerySolid in solids():
		names[solid.surface.id] = names.get(solid.surface.id, 0) + 1
	assert_does_not_have(names, &"tin", "that rings the farm")
	assert_has(names, &"stone")
	for node: Node in level.get_node(WORKS).find_children("*", "StaticBody3D", true, false):
		var body: StaticBody3D = node as StaticBody3D
		assert_eq(body.collision_layer, PhysicsLayers.WORLD, body.name)
		assert_eq(body.collision_mask, 0, body.name)
		assert_false(body.name.begins_with("Dummy"), "the drones' own name")


## The runs of the boundary along each of its four sides.
func test_no_wall_goes_on_for_long_without_a_way_through() -> void:
	var lines: Dictionary[String, PackedVector2Array] = {}
	for solid: ScenerySolid in solids():
		var size: Vector3 = solid.half * 2.0
		if span(solid).x > 0.2 or minf(size.x, size.z) > 1.6 or span(solid).y < LEAST_SOLID:
			continue
		var bounds: Rect2 = Rect2(outline(solid)[0], Vector2.ZERO)
		for corner: Vector2 in outline(solid):
			bounds = bounds.expand(corner)
		for side: Array in [["x", 108.0], ["x", -160.0], ["z", 104.0], ["z", -100.0]]:
			var is_x: bool = side[0] == "x"
			var across: float = bounds.get_center().y if is_x else bounds.get_center().x
			if absf(across - side[1]) > 0.2:
				continue
			var key: String = "%s %d" % side
			var run: Vector2 = Vector2(bounds.position.x, bounds.end.x)
			if not is_x:
				run = Vector2(bounds.position.y, bounds.end.y)
			var runs: PackedVector2Array = lines.get(key, PackedVector2Array())
			runs.append(run)
			lines[key] = runs
	assert_eq(lines.size(), 4, "all four sides")
	for key: String in lines:
		var runs: Array = Array(lines[key])
		runs.sort()
		var joined: Vector2 = runs[0]
		for run: Vector2 in runs:
			if run.x - joined.y >= GAP - 0.01:
				joined = run
			joined.y = maxf(joined.y, run.y)
			assert_lt(joined.y - joined.x, LONGEST_RUN, "%s: %s" % [key, joined])


static func _is_part(solid: ScenerySolid, all: Array[ScenerySolid]) -> bool:
	for other: ScenerySolid in all:
		if other != solid and span(other).y > span(solid).y - 0.01:
			var parts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(
				outline(other).duplicate(), outline(solid)
			)
			if not parts.is_empty() and _area(parts[0]) > _area(outline(solid)) * 0.3:
				return true
	return false


static func _area(points: PackedVector2Array) -> float:
	var twice: float = 0.0
	for index: int in points.size():
		twice += points[index].cross(points[(index + 1) % points.size()])
	return absf(twice) * 0.5


static func _name(solid: ScenerySolid) -> String:
	return "%s %s at %s" % [solid.surface.id, solid.half * 2.0, solid.at.origin]
