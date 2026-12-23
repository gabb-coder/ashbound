extends TerrainWalkCase
## The real player on ground that is streamed in round it.

## About as long as one scrape along the ground lasts, s.
const LONGEST_SILENCE: float = 0.65


func test_a_long_run_over_hills_and_cliffs_never_leaves_the_ground() -> void:
	arrive(HILLS, OVER_HILLS)
	hold(&"move_forward")
	hold(&"sprint")
	var settings: PlayerMovementSettings = player.movement_settings
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var lowest: float = 0.0
	var fastest: float = 0.0
	var way: float = 0.0
	var before: Vector3 = player.get_world_position()
	for tick: int in 90 * TICKS:
		await get_tree().physics_frame
		if tick % 40 == 0:
			player.rotate_y(rng.randf_range(-0.5, 0.5))
			hold(&"jump", rng.randf() < 0.1)
		lowest = minf(lowest, clearance())
		var at: Vector3 = player.get_world_position()
		var step: float = Vector2(at.x - before.x, at.z - before.z).length()
		fastest = maxf(fastest, step * TICKS)
		way += step
		before = at
	gut.p("%.0f m, fastest %.2f m/s, lowest %.4f m, %s" % [way, fastest, lowest, heard])
	assert_gt(way, 300.0)
	assert_gt(lowest, -0.05, "never in the ground")
	assert_lt(fastest, settings.sprint_speed * (1.0 + settings.downhill_bonus) + 0.1)
	assert_eq(manager.late_builds, 0)
	assert_ne(WorldOrigin.offset, Vector3i.ZERO, "the origin moved on the way")
	assert_gt(heard.get(&"footstep_dirt", 0), 100)


func test_over_a_cliff_it_slides_down_at_a_speed_a_body_can_bear() -> void:
	arrive(BROW, Vector2(0.0, -1.0))
	hold(&"move_forward")
	hold(&"sprint")
	var top: float = player.get_world_position().y
	var on_face: int = 0
	var fastest: float = 0.0
	var lowest: float = 0.0
	var hardest: float = 0.0
	var longest_silence: int = 0
	for _tick: int in 12 * TICKS:
		await get_tree().physics_frame
		var state: MovementState = player.get_movement_state()
		if state.stance == PlayerStance.Kind.SLIDE:
			on_face += 1
			var silent_for: int = Engine.get_physics_frames() - heard_in_frame
			longest_silence = maxi(longest_silence, silent_for)
		fastest = maxf(fastest, state.get_horizontal_speed())
		hardest = maxf(hardest, state.landing_speed)
		lowest = minf(lowest, clearance())
	var fallen: float = top - player.get_world_position().y
	gut.p("%.1f m down, %d ticks sliding, %.2f m/s, landed at %.2f m/s" % [
		fallen, on_face, fastest, hardest,
	])
	assert_gt(fallen, 15.0)
	assert_gt(on_face, TICKS)
	assert_lte(longest_silence, roundi(LONGEST_SILENCE * TICKS), "it scrapes all the way down")
	assert_lt(fastest, 8.0)
	assert_lt(hardest, 10.0)
	assert_gt(lowest, -0.05)


func test_a_cliff_cannot_be_climbed() -> void:
	arrive(BROW + Vector2(0.0, -50.0), Vector2(0.0, 1.0))
	var foot: float = player.get_world_position().y
	hold(&"move_forward")
	hold(&"sprint")
	for tick: int in 30 * TICKS:
		hold(&"jump", tick % 40 < 5)
		face(Vector2(sin(tick * 0.01), 1.0))
		await get_tree().physics_frame
	var at: Vector3 = player.get_world_position()
	var brow: float = height_at(BROW)
	gut.p("from %.1f to %.1f, the brow is at %.1f" % [foot, at.y, brow])
	assert_gt(clearance(), -0.05)
	assert_lt(at.z, BROW.y, "still below")


func test_a_downed_player_on_a_cliff_slides_to_its_foot_and_stays_down() -> void:
	arrive(BROW + Vector2(0.0, -12.0), Vector2(0.0, -1.0))
	player._locomotion.set_downed(true)
	var top: float = player.get_world_position().y
	for _tick: int in 15 * TICKS:
		await get_tree().physics_frame
	assert_lt(player.get_world_position().y, top - 5.0)
	assert_eq(player.get_movement_state().stance, PlayerStance.Kind.DOWNED)
	assert_almost_eq(player.velocity.length(), 0.0, 0.05, "at rest at the foot")
	assert_gt(clearance(), -0.05)


func test_the_rim_of_the_world_holds_the_player_in() -> void:
	arrive(Vector2(7700.0, 300.0), Vector2(1.0, 0.0))
	hold(&"move_forward")
	hold(&"sprint")
	var farthest: float = 0.0
	for tick: int in 120 * TICKS:
		hold(&"jump", tick % 40 < 5)
		await get_tree().physics_frame
		var at: Vector3 = player.get_world_position()
		farthest = maxf(farthest, Vector2(at.x, at.z).length())
	gut.p("got %.0f m out" % farthest)
	assert_lt(farthest, 8000.0)
	assert_eq(manager.late_builds, 0)
