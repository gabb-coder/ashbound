extends StoryLevelCase
## What the story puts into the yard, as the rest of the story finds it: its
## places, what can be held, the sledge, the sounds of its cues.

const PLACES: Array[StringName] = [
	&"sledge", &"vent.two", &"vent.five", &"vent.six", &"corrie", &"tam", &"peg",
]
const HOLDS: Array[StringName] = [
	&"take.lid.a", &"take.lid.b", &"take.lid.c", &"set.vent.two", &"set.vent.five",
	&"set.vent.six", &"pack.vent.two", &"pack.vent.five", &"pack.vent.six", &"ammo",
]
## What Cold Acre adds, which is in the level in both chapters.
const ACRE_HOLDS: Array[StringName] = [
	&"raise.one", &"raise.two", &"raise.three", &"raise.four", &"raise.five", &"raise.ledge",
	&"raise.tag", &"raise.on", &"look.coat", &"read.tag", &"ammo.supply", &"dress.supply",
]
## Where the vents stand in the yard, canonical.
const VENTS: Dictionary[StringName, Vector3] = {
	&"vent.two": Vector3(-7.0, 0.02, -20.0), &"vent.five": Vector3(1.0, 0.02, 11.0),
	&"vent.six": Vector3(-20.0, 0.02, -38.0),
}
## Where the story starts, canonical, and how far in the howls come, m.
const START: Vector3 = Vector3(-10.0, 0.0, 100.0)
const HOWL_AT: float = 74.0


func test_every_place_the_chapter_speaks_of_is_there() -> void:
	for id: StringName in PLACES:
		assert_not_null(_level.get_place(id), id)
	assert_null(_level.get_place(&"nowhere"))
	for id: StringName in VENTS:
		assert_almost_eq(_level.get_place(id).global_position, VENTS[id], Vector3.ONE * 0.001)
	var chapter: ChapterData = load("res://src/story/content/ch1/chapter.tres")
	for step: StoryStep in chapter.steps:
		if step.target != &"":
			assert_not_null(_level.get_place(step.target), "%s of %s" % [step.target, step.id])


func test_everything_that_can_be_held_is_there_once() -> void:
	var found: Array[StringName] = []
	for node: Node in get_tree().get_nodes_in_group(&"holdables"):
		found.append((node as Holdable).id)
		assert_ne((node as Holdable).prompt, "")
	found.sort()
	var wanted: Array[StringName] = HOLDS.duplicate()
	if found.size() > HOLDS.size():
		wanted.append_array(ACRE_HOLDS)
	wanted.sort()
	assert_eq(found, wanted)


func test_the_sledge_is_near_the_way_in_and_the_howl_comes_on_the_way() -> void:
	var from_start: float = _level.get_place(&"sledge").global_position.distance_to(START)
	assert_between(from_start, HOWL_AT + 8.0, HOWL_AT + 22.0)


func test_the_sledge_is_solid() -> void:
	await wait_physics_frames(2)
	var at: Vector3 = _level.get_place(&"sledge").global_position + Vector3.UP * 0.2
	var hit: Dictionary = WorldRay.cast(
		_level.get_world_3d().direct_space_state, at + Vector3.RIGHT * 4.0, at
	)
	assert_false(hit.is_empty())
	assert_eq(SurfaceMaterial.of(hit["collider"]).id, &"wood")


func test_animals_find_their_way_round_the_sledge() -> void:
	var baker: NavBaker = NavBaker.new()
	add_child_autofree(baker)
	baker.start(_yard, AABB(Vector3(-20.0, -2.0, -6.0), Vector3(50.0, 12.0, 40.0)))
	for frame: int in 600:
		if baker.is_ready():
			break
		await wait_physics_frames(1)
	assert_true(baker.is_ready())
	var middle: Vector3 = _level.get_place(&"sledge").global_position
	var path: PackedVector3Array = baker.find_path(
		middle + Vector3(6.0, 0.0, 0.0), middle + Vector3(-6.0, 0.0, 0.0)
	)
	assert_gt(path.size(), 2, "not straight through it")
	for index: int in path.size() - 1:
		var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(
			middle, path[index], path[index + 1]
		)
		assert_gt(Vector2(nearest.x - middle.x, nearest.z - middle.z).length(), 0.6)


func test_the_lids_stand_apart_on_the_sledge() -> void:
	for index: int in 3:
		assert_eq(_lid(index).get_place().kind, LidPlace.Kind.SLEDGE)
		var away: Vector3 = _lid(index).global_position - _level.get_place(&"sledge").global_position
		assert_lt(Vector2(away.x, away.z).length(), 1.2)
		assert_gt(away.y, 0.6)
	var apart: float = _lid(0).global_position.distance_to(_lid(1).global_position)
	assert_gt(apart, 0.25)


func test_ammunition_is_for_hands_that_are_free() -> void:
	var ammo: Holdable = _level.get_holdable(&"ammo")
	assert_true(ammo.is_open_to.call(ME))
	_complete(&"take.lid.a")
	assert_false(ammo.is_open_to.call(ME))
	_heard.clear()
	_hold(&"ammo", 2.0)
	_complete(&"ammo")
	assert_eq(_heard, [&"rifle_mag_in"] as Array[StringName])


func test_the_howls_and_the_stone_are_heard_once_as_their_cue_comes() -> void:
	var now: float = NetManager.session_time()
	Story.change({&"cue.howl_ahead": StoryCue.FIRED, &"cue.howl_ahead.at": now})
	assert_eq(_heard, [&"howl_far"] as Array[StringName])
	Story.change({&"cue.stone": StoryCue.FIRED, &"cue.stone.at": now})
	assert_eq(_heard.count(&"stone_fall"), 1)


func test_a_cue_that_came_long_ago_is_not_heard() -> void:
	var then: float = NetManager.session_time() - LONG_AGO
	Story.change({&"cue.howl_ahead": StoryCue.FIRED, &"cue.howl_ahead.at": then})
	Story.change({&"cue.howl_behind": StoryCue.FIRED})
	assert_eq(_heard.size(), 0)


## The floating origin moves with everything the story put here.
func test_a_lid_lies_in_the_same_place_after_the_origin_has_shifted() -> void:
	Story.set_carry(&"lid.a", ME, Vector3.ZERO, 0.0)
	Story.set_carry(&"lid.a", 0, Vector3(3.0, 0.0, 5.0), 0.0)
	assert_true(WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0)))
	await wait_physics_frames(2)
	var at: Vector3 = WorldOrigin.to_world(_lid(0).global_position)
	assert_almost_eq(at, Vector3(3.0, 0.0, 5.0), Vector3.ONE * 0.01)
	Story.set_carry(&"lid.b", ME, Vector3.ZERO, 0.0)
	Story.set_carry(&"lid.b", 0, Vector3(6.0, 0.0, 5.0), 0.0)
	assert_almost_eq(
		WorldOrigin.to_world(_lid(1).global_position), Vector3(6.0, 0.0, 5.0), Vector3.ONE * 0.01
	)
