extends MovementCase
## The host believes how a player with a lid in their hands moves, through
## every kind of connection: taking it up and putting it down at a run and
## in mid-jump included.
##
## The way taken here keeps out of gullies with both sides too steep to stand
## on. There MovementJudge refuses anyone who hops about, lid or no lid: small
## rises use up its climb_slack and the drops between give none of it back.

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


func test_carrying_over_hills() -> void:
	arrive(HILLS, OVER_HILLS)
	hold(&"move_forward")
	hold(&"sprint")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for stretch: int in 40:
		var peer_id: int = NetManager.HOST_PEER_ID if stretch % 4 < 3 else 0
		Story.set_carry(LID, peer_id, player.get_world_position(), 0.0)
		player.rotate_y(rng.randf_range(-0.5, 0.5))
		hold(&"crouch", rng.randf() < 0.15)
		await record(20)
		hold(&"jump", rng.randf() < 0.5)
		await record(20)
	await assert_believed("carrying")
