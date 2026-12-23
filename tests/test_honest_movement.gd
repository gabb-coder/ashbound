extends MovementCase
## Whatever a real player does with its body, the host believes it: over
## hills and cliffs, down, respawned, and through the worst connections.


func test_running_and_jumping_over_hills_and_moves_of_the_origin() -> void:
	arrive(HILLS, OVER_HILLS)
	hold(&"move_forward")
	hold(&"sprint")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	for _stretch: int in 90:
		player.rotate_y(rng.randf_range(-0.5, 0.5))
		hold(&"jump", rng.randf() < 0.4)
		hold(&"crouch", rng.randf() < 0.15)
		await record(40)
	assert_ne(WorldOrigin.offset, Vector3i.ZERO, "the origin moved on the way")
	assert_gt(track.stances.count(PlayerStance.Kind.SLIDE), TICKS, "it slid")
	await assert_believed("hills")


## These ways lead onto faces a fraction of a degree too steep to stand on,
## where a player still gets a foothold here and there to hop from.
func test_hopping_about_on_faces_just_too_steep_to_stand_on() -> void:
	for way: int in [1, 6, 9]:
		track = MovementTrack.new()
		arrive(HILLS, OVER_HILLS)
		hold(&"move_forward")
		hold(&"sprint")
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = way
		for _stretch: int in 60:
			player.rotate_y(rng.randf_range(-0.5, 0.5))
			hold(&"crouch", rng.randf() < 0.15)
			await record(20)
			hold(&"jump", rng.randf() < 0.5)
			await record(20)
		await assert_believed("steep face, way %d" % way)
		player.free()


func test_down_a_cliff_and_hopping_down_it() -> void:
	for hops: bool in [false, true]:
		track = MovementTrack.new()
		arrive(BROW, Vector2(0.0, -1.0))
		hold(&"move_forward")
		hold(&"sprint")
		await ticks(20)
		for tick: int in 12 * TICKS:
			hold(&"jump", hops and tick % 20 < 4)
			await record(1)
		assert_gt(track.places[0].y - player.get_world_position().y, 15.0)
		await assert_believed("cliff, hopping" if hops else "cliff")
		player.free()


func test_a_player_downed_on_a_cliff() -> void:
	arrive(BROW + Vector2(0.0, 3.0), Vector2(0.0, -1.0))
	hold(&"move_forward")
	hold(&"sprint")
	await ticks(20)
	await record(TICKS)
	set_down(true)
	await record(15 * TICKS)
	assert_lt(player.get_world_position().y, track.places[0].y - 5.0)
	await assert_believed("downed on a cliff")


func test_crawling_every_way_across_a_slope() -> void:
	arrive(HILLS, OVER_HILLS)
	await ticks(20)
	hold(&"move_forward")
	await record(TICKS)
	set_down(true)
	for _turn: int in 8:
		player.rotate_y(TAU / 8.0)
		await record(3 * TICKS)
	set_down(false)
	await record(2 * TICKS)
	await assert_believed("crawling")


func test_along_the_rim_of_the_world() -> void:
	arrive(Vector2(7820.0, 300.0), Vector2(1.0, 0.0))
	hold(&"move_forward")
	hold(&"sprint")
	for tick: int in 40 * TICKS:
		hold(&"jump", tick % 40 < 5)
		if tick % 300 == 299:
			player.rotate_y(0.8)
		await record(1)
	await assert_believed("rim")


## The respawns are 2.5 km apart, and the player learns of them late.
func test_downed_then_respawned_far_away() -> void:
	arrive(BROW + Vector2(0.0, -40.0), Vector2(0.0, -1.0))
	add_pad()
	hold(&"move_forward")
	hold(&"sprint")
	await ticks(20)
	for life: int in 5:
		await record(3 * TICKS)
		set_down(true)
		await record(4 * TICKS)
		respawn(Vector3(2.0, 0.0, 6.0) if life % 2 == 0 else Vector3(BROW.x, height_at(BROW), BROW.y))
		await record(3 * TICKS)
	await assert_believed("respawns")


func test_falling_off_a_wall_no_ground_is_as_steep_as() -> void:
	arrive(Vector2(20.0, 20.0), Vector2(1.0, 0.0))
	add_pad()
	add_obstacle(Vector3(20.0, 15.0, 20.0), Vector3(8.0, 30.0, 8.0))
	await ticks(3)
	player.place(Vector3(20.0, 30.0, 20.0))
	hold(&"move_forward")
	hold(&"sprint")
	await record(6 * TICKS)
	assert_lt(player.get_world_position().y, 1.0)
	await assert_believed("fall")


func test_over_and_onto_the_obstacles_of_an_arena() -> void:
	arrive(Vector2(-3.0, 0.0), Vector2(0.0, -1.0))
	add_pad()
	# A step to walk up, crates to climb, a thin barrier, and one too high.
	var tops: Array[Vector3] = [
		Vector3(2.0, 0.3, 2.0), Vector3(2.0, 0.5, 2.0), Vector3(2.0, 1.0, 2.0),
		Vector3(2.0, 1.2, 0.12), Vector3(2.0, 2.0, 2.0),
	]
	for lane: int in tops.size():
		add_obstacle(Vector3(lane * 4.0, tops[lane].y * 0.5, -8.0), tops[lane])
	var vaults: int = 0
	for lane: int in tops.size():
		for run: int in 3:
			track = MovementTrack.new()
			player.place(Vector3(lane * 4.0, 0.0, -2.0))
			face(Vector2(0.0, -1.0))
			hold(&"move_forward")
			hold(&"sprint", run > 0)
			for tick: int in 3 * TICKS:
				hold(&"jump", tick % (30 - run * 8) < 6)
				await record(1)
			vaults += track.stances.count(PlayerStance.Kind.VAULT)
			await assert_believed("%.1f m high, run %d" % [tops[lane].y, run])
	assert_gt(vaults, TICKS, "it climbed")


## Crouched, then prone on top of a crate, where only the crate holds it up.
func test_standing_still_on_something() -> void:
	arrive(Vector2(0.0, 0.0), Vector2(0.0, -1.0))
	add_pad()
	add_obstacle(Vector3(0.0, 1.5, -8.0), Vector3(1.0, 3.0, 1.0))
	await ticks(3)
	player.place(Vector3(0.7, 3.05, -8.0))
	await record(5 * TICKS)
	set_down(true)
	await record(5 * TICKS)
	assert_gt(player.get_world_position().y, 2.9, "still on it, at its very edge")
	await assert_believed("perched")
