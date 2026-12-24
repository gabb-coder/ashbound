extends GutTest
## Where the story puts players down (StoryStarts): at a chapter's start in
## its first step, and at the last place reached after that.

var _acre: ChapterData = ChapterData.named("ch2")


func _state(step: StringName, more: Dictionary = {}) -> StoryState:
	var state: StoryState = StoryState.new_story(&"ch2")
	state.apply({StoryState.STEP: step})
	state.apply(more)
	return state


func test_the_crew_starts_side_by_side_and_wakes_there_until_it_gets_somewhere() -> void:
	var state: StoryState = _state(&"walk_out")
	for index: int in 4:
		assert_eq(StoryStarts.start_point(_acre, state, index), _acre.places.start[index])
		assert_eq(StoryStarts.wake_point(_acre, state, index), _acre.places.start[index])
	assert_eq(StoryStarts.wake_point(_acre, state, 9), _acre.places.start[1], "never out of spots")


func test_who_joins_in_the_first_step_starts_with_the_rest() -> void:
	var state: StoryState = _state(&"walk_out", {&"cue.at_one": &"fired"})
	assert_eq(StoryStarts.start_point(_acre, state, 2), _acre.places.start[2])
	assert_eq(StoryStarts.wake_point(_acre, state, 2), _acre.places.wakes[0].spots[2])


func test_the_last_place_on_the_way_counts_whatever_was_reached_when() -> void:
	var state: StoryState = _state(&"uphill", {
		&"cue.at_four": &"fired", &"cue.at_one": &"fired",
	})
	assert_eq(StoryStarts.last_reached(_acre.places, state).id, &"man.four")
	state.apply({&"cue.at_ledge": &"fired"})
	assert_eq(StoryStarts.start_point(_acre, state, 0), _acre.places.wakes[-1].spots[0])


func test_nobody_wakes_by_the_fallen_man_until_he_stands() -> void:
	var state: StoryState = _state(&"fallen_man", {
		&"cue.at_two": &"fired", &"man.three": &"down",
	})
	assert_eq(StoryStarts.last_reached(_acre.places, state).id, &"man.two")
	state.apply({&"man.three": &"up"})
	assert_eq(StoryStarts.last_reached(_acre.places, state).id, &"man.three")


func test_chapter_one_is_as_it_was() -> void:
	var yard: ChapterData = ChapterData.named("ch1")
	var state: StoryState = StoryState.new_story(&"ch1")
	assert_eq(StoryStarts.start_point(yard, state, 1), Vector3(-8.0, 0.0, 100.0))
	assert_eq(StoryStarts.wake_point(yard, state, 3), Vector3(6.0, 0.0, 0.0))
	state.apply({StoryState.STEP: &"lid_two"})
	assert_eq(StoryStarts.start_point(yard, state, 1), Vector3(2.0, 0.0, 0.0))


func test_free_roam_and_a_chapter_without_places_have_nothing_to_say() -> void:
	assert_eq(StoryStarts.here(0), StoryStarts.NONE)
	assert_eq(StoryStarts.wake(0), StoryStarts.NONE)
	assert_eq(StoryStarts.wake_point(ChapterData.new(), _state(&"x"), 0), StoryStarts.NONE)
	assert_null(ChapterData.named("../ch1"))


func test_they_look_where_the_chapter_goes() -> void:
	var state: StoryState = _state(&"walk_out")
	var start: Vector3 = _acre.places.start[0]
	assert_almost_eq(StoryStarts.facing_at(_acre, state, start), _acre.places.start_facing, 0.001)
	assert_almost_eq(_acre.places.start_facing, _yaw(start, _acre.places.at[&"man.one"]), 0.2,
		"which is towards the first man")
	state.apply({StoryState.STEP: &"tile_yard"})
	var ledge: Vector3 = _acre.places.wakes[-1].spots[0]
	assert_almost_eq(
		StoryStarts.facing_at(_acre, state, ledge), _yaw(ledge, _acre.places.at[&"coat"]), 0.001)
	var yard: ChapterData = ChapterData.named("ch1")
	assert_eq(StoryStarts.facing_at(yard, StoryState.new_story(&"ch1"), Vector3.ZERO), 0.0)
	state.apply({StoryState.STEP: &"lid_two"})
	assert_true(is_nan(StoryStarts.facing_at(yard, state, Vector3.ZERO)), "as they were")


static func _yaw(from: Vector3, to: Vector3) -> float:
	var way: Vector3 = to - from
	return Vector3.FORWARD.signed_angle_to(Vector3(way.x, 0.0, way.z), Vector3.UP)
