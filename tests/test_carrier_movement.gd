extends MovementCase
## The host believes how a player with a lid in their hands moves, through
## every kind of connection: taking it up and putting it down at a run and
## in mid-jump included.

const LID: StringName = &"lid.a"


func before_each() -> void:
	super()
	GameState.world_kind = GameState.WorldKind.STORY
	Story.state = StoryState.new_story(&"ch1")


func after_each() -> void:
	Story._messages.live.forget()
	Story.state = StoryState.new()
	GameState.world_kind = GameState.WorldKind.FREE
	super()


func _give(has_lid: bool) -> void:
	var peer_id: int = NetManager.HOST_PEER_ID if has_lid else 0
	Story.set_carry(LID, peer_id, player.get_world_position(), 0.0)
	track.lids[track.places.size()] = has_lid


func test_carrying_over_hills() -> void:
	arrive(HILLS, OVER_HILLS)
	hold(&"move_forward")
	hold(&"sprint")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for stretch: int in 40:
		if stretch % 4 == 0 or stretch % 4 == 3:
			_give(stretch % 4 == 0)
		player.rotate_y(rng.randf_range(-0.5, 0.5))
		hold(&"crouch", rng.randf() < 0.15)
		await record(20)
		hold(&"jump", rng.randf() < 0.5)
		await record(20)
	await assert_believed("carrying")


## Long enough for the host to hold the player to a walk, and then a run.
func test_carrying_a_long_way_down_and_up_and_running_on() -> void:
	arrive(HILLS, OVER_HILLS)
	hold(&"move_forward")
	hold(&"sprint")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for leg: int in 6:
		_give(leg % 2 == 0)
		for _stretch: int in 30 if leg % 2 == 0 else 6:
			player.rotate_y(rng.randf_range(-0.5, 0.5))
			hold(&"jump", rng.randf() < 0.3)
			await record(40)
	await assert_believed("carrying far")


## With its own peer's hands off it: it runs as if it had no lid.
func test_running_with_a_lid_is_sent_back() -> void:
	arrive(Vector2(0.0, 110.0), Vector2(0.0, -1.0))
	add_pad()
	hold(&"move_forward")
	hold(&"sprint")
	await ticks(TICKS)
	track.lids[0] = true
	await record(30 * TICKS)
	assert_gt(track.fastest(30), 6.0)
	assert_between(await caught_after(Callable()), 6.0, 15.0)
