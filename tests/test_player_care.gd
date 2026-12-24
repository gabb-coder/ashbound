extends HealthCase
## What the story does for the crew's bodies on the host (PlayerCare): a
## wound dressed, never above full health and only for someone up; and
## everybody whole at a chapter's start, whatever became of them. What a
## client hears of it is in test_player_health_net.gd.

const FRIEND: int = 5
const OTHER: int = 6
const PLACES: ChapterPlaces = preload("res://src/story/content/ch2/places.tres")


func before_each() -> void:
	super()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryChapters.prepared(&"ch2")


func after_each() -> void:
	GameState.world_kind = GameState.WorldKind.FREE
	Story.state = StoryState.new()
	super()


func test_a_dressed_wound_gives_health_back_and_keeps_the_rest() -> void:
	health.damage(LOCAL, 80.0, LOCAL_AT, &"test")
	raised.clear()
	assert_true(PlayerCare.heal(LOCAL, 60.0))
	assert_eq(raised.entries, [
		[&"player_condition_changed", LOCAL, ALIVE, 0.0],
		[&"player_health_changed", LOCAL, 80.0, 100.0],
	], "no revive, no death, no sound of its own")


func test_nobody_gets_more_than_full_health() -> void:
	health.damage(LOCAL, 10.0, LOCAL_AT, &"test")
	assert_true(PlayerCare.heal(LOCAL, 60.0))
	assert_eq(health.get_health(LOCAL), 100.0)
	raised.clear()
	assert_false(PlayerCare.heal(LOCAL, 60.0), "there is nothing to dress")
	assert_eq(raised.entries, [])


func test_only_the_living_are_dressed_and_only_by_a_real_amount() -> void:
	add_teammate(FRIEND)
	health.damage(LOCAL, 50.0, LOCAL_AT, &"test")
	for amount: float in [0.0, -5.0, INF, NAN]:
		assert_false(PlayerCare.heal(LOCAL, amount), str(amount))
	assert_eq(health.get_health(LOCAL), 50.0)
	assert_false(PlayerCare.heal(99, 60.0), "nobody of that name")
	var dies_at: float = put_down(FRIEND)
	assert_false(PlayerCare.heal(FRIEND, 60.0), "down")
	assert_eq(health.get_vitals(FRIEND).timer_ends_at, dies_at)
	health.advance(dies_at)
	assert_false(PlayerCare.heal(FRIEND, 60.0), "dead")
	assert_eq(health.get_condition(FRIEND), DEAD)


func test_what_protects_someone_just_up_again_goes_on() -> void:
	add_teammate(FRIEND)
	put_down(FRIEND)
	health.request_revive(FRIEND, true)
	health.advance(health.get_vitals(FRIEND).revive_ends_at)
	assert_eq(health.get_health(FRIEND), 30.0)
	var until: float = health.get_vitals(FRIEND).timer_ends_at
	assert_true(PlayerCare.heal(FRIEND, 60.0))
	assert_eq([health.get_health(FRIEND), health.get_vitals(FRIEND).timer_ends_at], [90.0, until])


func test_everybody_is_brought_whole_whatever_became_of_them() -> void:
	add_teammate(FRIEND)
	add_teammate(OTHER)
	health.damage(LOCAL, 40.0, LOCAL_AT, &"test")
	health.advance(put_down(OTHER))
	assert_eq(health.get_condition(OTHER), DEAD)
	put_down(FRIEND)
	health.request_revive(FRIEND, true)
	assert_eq(health.get_vitals(FRIEND).reviver_peer_id, LOCAL)
	raised.clear()
	PlayerCare.bring_everyone()
	# The local player is in no roster while there is no session: the friends
	# are the first and the second of it.
	assert_eq(raised.of(&"player_respawned"), [
		[FRIEND, PLACES.start[0]], [OTHER, PLACES.start[1]],
	])
	assert_eq(raised.of(&"revive_progress_changed"), [[FRIEND, 0, 0.0, 0.0]], "let go of first")
	assert_eq(raised.of(&"player_revived"), [])
	assert_eq(raised.of(&"player_died"), [])
	for peer_id: int in [FRIEND, OTHER]:
		assert_eq([health.get_condition(peer_id), health.get_health(peer_id)], [ALIVE, 100.0])
		assert_true(health.is_protected(peer_id))
	health.advance(now() + 60.0)
	assert_eq(raised.of(&"player_respawned").size(), 2, "and nobody is brought twice")


func test_alone_one_is_brought_too_and_in_free_roam_nobody() -> void:
	health.damage(LOCAL, 40.0, LOCAL_AT, &"test")
	raised.clear()
	PlayerCare.bring_everyone()
	assert_eq(raised.of(&"player_respawned"), [[LOCAL, PLACES.start[0]]])
	assert_eq(health.get_health(LOCAL), 100.0)
	GameState.world_kind = GameState.WorldKind.FREE
	raised.clear()
	PlayerCare.bring_everyone()
	assert_eq(raised.entries, [])


## The rest of the chapter: whoever dies wakes at the last place the crew has
## come to, whole; and on the next spot if somebody stands on theirs.
func test_waking_is_at_the_last_place_reached_and_heals() -> void:
	Story.state.apply({StoryState.STEP: &"house", &"cue.at_five": StoryCue.FIRED})
	add_teammate(FRIEND)
	add_teammate(OTHER, StoryStarts.wake(0))
	health.advance(put_down(FRIEND))
	health.advance(health.get_vitals(FRIEND).timer_ends_at)
	assert_eq(raised.of(&"player_respawned"), [[FRIEND, StoryStarts.wake(1)]])
	assert_ne(StoryStarts.wake(1), PLACES.start[1])
	assert_eq([health.get_condition(FRIEND), health.get_health(FRIEND)], [ALIVE, 100.0])
