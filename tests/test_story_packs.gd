extends StoryPacksCase
## The story's animals on the host, in the real yard: called by number, each
## at most once, never after it was killed; roused rather than made again;
## fewer at once for one player; when it is quiet; when the beaten are taken
## away; and what becomes of them all when everyone falls.

const FAR_OFF: Vector3 = Vector3(-7.0, 0.0, -16.0)
const SHARE: float = 0.75
## Hearing is off by this at the most for a sound this near, m.
const HEARING_ERROR: float = 7.5


func _kill(monster: Monster) -> void:
	Combat.damage_target(monster.get_target_id(), 1000.0, &"body", HOST)


func _share(monster: Monster) -> float:
	return monster.damageable.health / monster.damageable.max_health


func test_a_called_animal_comes_to_look_into_what_it_heard() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT * 2.0)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	assert_eq(story.waiting_count(), 3)
	assert_false(story.is_quiet(), "from the moment they are called")
	await _until_all_came()
	for number: int in ARCH_THREE:
		var monster: Monster = story.get_animal(number)
		assert_eq([monster.kind, monster.roster_number], [&"fetcher", number])
		assert_eq(monster.den_index, NORTH)
		assert_eq([monster.state, monster.state_aux], [INVESTIGATE, Percept.Kind.THREAT])
		assert_lt(monster.state_param.distance_to(VENT_TWO), HEARING_ERROR)
		assert_eq(_share(monster), 1.0)
		assert_eq(status[number], StoryPacks.MET)
	assert_false(container.one_player)
	var at: Vector3 = story.get_animal(1).get_world_position()
	await wait_seconds(3.0)
	var nearer: float = story.get_animal(1).get_world_position().distance_to(VENT_TWO)
	assert_lt(nearer, at.distance_to(VENT_TWO) - 4.0, "and is on its way")


func test_one_called_for_later_comes_later() -> void:
	await _yard()
	_player(2, FAR_OFF)
	story.call_pack(EAST, VENT_SIX, [4], SHARE, 25.0)
	await wait_physics_frames(5)
	assert_eq(story.waiting_count(), 1)
	assert_true(story.is_quiet(), "until its time is up")
	story._clock += 25.0
	await wait_physics_frames(2)
	assert_eq(story.waiting_count(), 0)
	assert_almost_eq(_share(story.get_animal(4)), SHARE, 0.001)


func test_one_in_the_yard_is_never_made_twice_and_the_killed_never_come() -> void:
	await _yard()
	_player(2, FAR_OFF)
	var friend: Player = _player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	assert_eq(story.waiting_count(), 3, "called twice, coming once")
	await _until_all_came()
	var hunting: Monster = story.get_animal(1)
	var lying: Monster = story.get_animal(2)
	_kill(story.get_animal(3))
	await wait_physics_frames(2)
	assert_eq(status[3], StoryPacks.KILLED)
	_kill_share(hunting, 0.2)
	hunting.set_state(MonsterStateId.Id.SEARCH, FAR_OFF)
	_kill_share(lying, 0.6)
	_lay_down(lying)
	# By it, so that it is not taken away meanwhile.
	friend.global_position = lying.global_position + Vector3(0.0, 0.0, 6.0)
	await wait_physics_frames(_ticks(lying.archetype.lie_down_seconds) + 2)
	story.call_pack(NORTH, VENT_SIX, ARCH_THREE, SHARE)
	assert_eq(story.waiting_count(), 2, "not the one that was killed")
	await _until_all_came()
	assert_eq(Combat.enemies.get_monsters().size(), 3, "two and the corpse")
	assert_eq(story.get_animal(1), hunting)
	assert_almost_eq(_share(hunting), 0.8, 0.001, "it joins in as it is")
	assert_ne(hunting.state, INVESTIGATE, "busy as it was")
	assert_eq(story.get_animal(2), lying)
	assert_eq([lying.state, lying.state_aux], [YIELD, RISING], "the beaten one gets up")
	assert_false(lying.has_given_up())
	assert_eq(story._busy_count(), 2, "and counts as up from then on")
	assert_false(story.is_quiet())
	assert_almost_eq(_share(lying), SHARE, 0.001)
	assert_lt(lying.state_param.distance_to(VENT_SIX), HEARING_ERROR)
	await wait_seconds(lying.archetype.get_up_seconds + 0.1)
	assert_ne(lying.state, YIELD, "then it is on its feet, and sees who is there")


## Takes `share` of `monster`'s health.
func _kill_share(monster: Monster, share: float) -> void:
	var left: float = monster.damageable.health - monster.damageable.max_health * share
	Combat.enemies.set_health(monster, left)


func test_one_killed_while_it_was_called_for_does_not_come_back() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, [1])
	await _until_all_came()
	story.call_pack(NORTH, VENT_SIX, [1], SHARE, 25.0)
	_kill(story.get_animal(1))
	await wait_physics_frames(2)
	story._clock += 25.0
	await wait_physics_frames(3)
	assert_eq(story.waiting_count(), 0)
	assert_null(story.get_animal(1))
	assert_eq(status[1], StoryPacks.KILLED)


func test_alone_no_more_than_four_are_up_at_once_and_they_tire_sooner() -> void:
	await _yard()
	_player(2, FAR_OFF)
	story.call_pack(NORTH, VENT_SIX, ARCH_THREE)
	story.call_pack(EAST, VENT_SIX, EAST_THREE)
	await wait_physics_frames(20)
	assert_true(container.one_player)
	assert_eq([Combat.enemies.get_monsters().size(), story.waiting_count()], [4, 2])
	_lay_down(story.get_animal(1))
	await wait_physics_frames(3)
	assert_eq(story.waiting_count(), 1, "one down, one more comes")
	_player(3, FAR_OFF + Vector3.RIGHT)
	await wait_physics_frames(3)
	assert_eq(story.waiting_count(), 0, "a friend is here: the rest come")
	assert_false(container.one_player)


func test_nothing_comes_while_nobody_is_alive() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_set_dead(2)
	story.call_pack(NORTH, VENT_TWO, [1])
	await wait_physics_frames(10)
	assert_eq(story.waiting_count(), 1)
	assert_eq(Combat.enemies.get_monsters().size(), 0)


func test_it_is_quiet_once_each_is_dead_beaten_or_back_at_rest() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	assert_true(story.is_quiet(), "nothing called")
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	await _until_all_came()
	assert_false(story.is_quiet())
	assert_eq(story.quiet_for(), 0.0)
	_kill(story.get_animal(1))
	watch_signals(story)
	story.get_animal(2).set_state(YIELD)
	assert_signal_emitted_with_parameters(story, "gave_up", [2])
	await wait_physics_frames(2)
	assert_false(story.is_quiet(), "one is still about")
	_rest(story.get_animal(3))
	await wait_physics_frames(2)
	assert_false(story.is_quiet(), "back at rest, but only just")
	story._clock += story.settings.calm_seconds
	assert_true(story.is_quiet())
	await wait_physics_frames(_ticks(0.5))
	assert_between(story.quiet_for(), 0.4, 0.4 + story.settings.calm_seconds + 0.2)


## `monster` is back at rest, and out of its mind, so that it stays there.
func _rest(monster: Monster) -> void:
	monster.thinking.disconnect(MonsterBrain.of(monster).think)
	monster.set_state(MonsterStateId.Id.ROAM)


## Has every animal in `numbers` back at rest for long enough to be calm.
func _calm(numbers: PackedInt32Array) -> void:
	for number: int in numbers:
		_rest(story.get_animal(number))
	await wait_physics_frames(2)
	story._clock += story.settings.calm_seconds
	assert_true(story.is_quiet(), "all calm")


func test_a_calm_one_called_again_is_not_quiet_from_that_moment_on() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, [1])
	await _until_all_came()
	await _calm([1])
	await wait_physics_frames(_ticks(0.3))
	assert_gt(story.quiet_for(), 0.2)
	story.call_pack(NORTH, VENT_SIX, [1])
	assert_eq([story.is_quiet(), story.quiet_for()], [false, 0.0], "due")
	story._physics_process(0.01)
	assert_eq([story.waiting_count(), story.get_animal(1).state], [0, INVESTIGATE], "roused")
	assert_eq([story.is_quiet(), story.quiet_for()], [false, 0.0], "in that same tick")


func test_a_calm_one_that_hunts_again_is_not_quiet() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, [1])
	await _until_all_came()
	await _calm([1])
	story.get_animal(1).set_state(MonsterStateId.Id.HUNT, Vector3.ZERO, 2)
	assert_false(story.is_quiet(), "at once")
	await wait_physics_frames(2)
	assert_eq([story.is_quiet(), story.quiet_for()], [false, 0.0])
	story.get_animal(1).set_state(MonsterStateId.Id.ROAM)
	await wait_physics_frames(2)
	assert_false(story.is_quiet(), "and its rest is counted afresh")


func test_quiet_is_counted_from_when_one_that_could_not_come_was_due() -> void:
	await _yard()
	_player(2, FAR_OFF)
	await wait_physics_frames(_ticks(0.3))
	status[1] = StoryPacks.MET
	story.call_pack(NORTH, VENT_TWO, [1])
	status[1] = StoryPacks.KILLED
	story._physics_process(0.01)
	assert_eq([story.waiting_count(), story.is_quiet()], [0, true])
	assert_lt(story.quiet_for(), 0.02, "it was not quiet while one was due")


func test_alone_a_calm_one_called_again_waits_for_a_place_too() -> void:
	await _yard()
	_player(2, FAR_OFF)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	await _until_all_came()
	await _calm(ARCH_THREE)
	story.call_pack(EAST, VENT_SIX, EAST_THREE)
	await wait_physics_frames(5)
	assert_eq(story.waiting_count(), 0, "the calm hold no place")
	story.call_pack(NORTH, VENT_SIX, ARCH_THREE)
	await wait_physics_frames(10)
	assert_eq([story._busy_count(), story.waiting_count()], [4, 2])
	_lay_down(story.get_animal(4))
	await wait_physics_frames(3)
	assert_eq([story._busy_count(), story.waiting_count()], [4, 1], "one down, one more")


func test_one_knocked_about_is_roused_only_once_it_is_over_it() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, [1])
	await _until_all_came()
	var monster: Monster = story.get_animal(1)
	monster.give_up()
	monster.set_state(MonsterStateId.Id.STAGGER, Vector3.BACK, MonsterStateId.STAGGER_HEAVY)
	story.call_pack(NORTH, VENT_SIX, [1], SHARE)
	await wait_physics_frames(3)
	assert_eq([monster.state, story.waiting_count()], [MonsterStateId.Id.STAGGER, 1])
	await _until_all_came()
	assert_eq([monster.state, monster.state_aux], [INVESTIGATE, Percept.Kind.THREAT])
	assert_almost_eq(_share(monster), SHARE, 0.001)


func test_a_guest_brings_nothing_in() -> void:
	await _yard()
	_player(2, FAR_OFF)
	story.get_parent().remove_child(story)
	_client_branch().add_child(story)
	story.call_pack(NORTH, VENT_TWO, [1])
	await wait_physics_frames(5)
	assert_eq(story.waiting_count(), 1)
	assert_eq(Combat.enemies.get_monsters().size(), 0)


func test_one_player_is_forgotten_once_the_story_goes() -> void:
	await _yard()
	_player(2, FAR_OFF)
	await wait_physics_frames(2)
	assert_true(container.one_player)
	remove_child(story)
	assert_false(container.one_player)


func test_a_beaten_one_is_taken_away_only_when_no_living_player_minds() -> void:
	await _yard()
	var near: Player = _player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, [1])
	await _until_all_came()
	var monster: Monster = story.get_animal(1)
	var away: Vector3 = monster.get_world_position()
	near.global_position = away + Vector3(0.0, 0.0, 25.0)
	monster.global_position = away
	_player(4, away + Vector3(3.0, 0.0, 6.0))
	_lay_down(monster)
	var looks: int = _ticks(story.settings.look_seconds * 2.5)
	await wait_physics_frames(looks)
	assert_not_null(story.get_animal(1), "someone is by it")
	_set_dead(4)
	near.global_position = away + Vector3.UP * 30.0
	await wait_physics_frames(looks)
	assert_not_null(story.get_animal(1), "someone far off sees it")
	near.global_position = FAR_OFF
	await wait_physics_frames(looks)
	assert_null(story.get_animal(1), "the dead do not count")
	assert_eq(status[1], StoryPacks.HOME)
	assert_eq(Combat.enemies.get_monsters().size(), 0)
	story.call_pack(NORTH, VENT_SIX, [1], SHARE)
	await _until_all_came()
	assert_not_null(story.get_animal(1), "taken away, it can be made again")


func test_when_all_fall_the_living_go_home_healed_and_nothing_more_comes() -> void:
	await _yard()
	_player(2, FAR_OFF)
	_player(3, FAR_OFF + Vector3.RIGHT)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	await _until_all_came()
	story.call_pack(EAST, VENT_SIX, EAST_THREE, 1.0, 10.0)
	_kill(story.get_animal(1))
	_kill_share(story.get_animal(2), 0.4)
	await wait_physics_frames(2)
	watch_signals(story)
	var rising: Monster = story.get_animal(3)
	rising.set_state(YIELD, VENT_TWO, RISING)
	story.send_home_all()
	assert_eq(story.waiting_count(), 0)
	for number: int in [2, 3]:
		var monster: Monster = story.get_animal(number)
		assert_eq([monster.state, _share(monster)], [YIELD, 1.0])
	assert_eq(rising.state_aux, RISING, "not dropped where it stood half up")
	assert_signal_not_emitted(story, "gave_up", "nobody has beaten them")
	assert_true(story.is_quiet())
	await wait_seconds(rising.archetype.get_up_seconds + 0.1)
	assert_eq([rising.state, rising.state_aux], [YIELD, MonsterStateId.YIELD_WALKING])
	assert_true(story.is_quiet())


func test_what_becomes_of_them_is_kept_in_the_story() -> void:
	await _yard()
	story.report = StoryPacks._tell_story
	story.status_of = StoryPacks._ask_story
	var kept: StoryState = Story.state
	Story.state = StoryState.new_story(&"ch1")
	Story.state.apply({&"fetcher.2": &"killed"})
	_player(2, FAR_OFF)
	story.call_pack(NORTH, VENT_TWO, ARCH_THREE)
	assert_eq(story.waiting_count(), 2, "Juniper was killed")
	await _until_all_came()
	_kill(story.get_animal(3))
	await wait_physics_frames(2)
	assert_eq(Story.state.flag(&"fetcher.1"), &"met")
	assert_eq(Story.state.flag(&"fetcher.3"), &"killed")
	Story.state = kept
