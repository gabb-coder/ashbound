extends GutTest

const SETTINGS: SoundPropagation = preload("res://src/audio/default_sound_propagation.tres")
const LISTENER: Vector3 = Vector3(0.0, 1.6, 0.0)

var _space: PhysicsDirectSpaceState3D


func before_each() -> void:
	_space = get_tree().root.find_world_3d().direct_space_state


func _blocked(source: Vector3) -> float:
	return Occlusion.measure(_space, source, LISTENER, SETTINGS)


func test_a_distant_sound_arrives_later_and_a_near_one_at_once() -> void:
	assert_almost_eq(SETTINGS.delay_for(343.0), 1.0, 0.0001, "343 m takes a second")
	assert_almost_eq(SETTINGS.delay_for(100.0), 100.0 / 343.0, 0.0001)
	assert_eq(SETTINGS.delay_for(3.0), 0.0, "too close to hold back")
	var instant: SoundPropagation = SoundPropagation.new()
	instant.speed_of_sound = 0.0
	assert_eq(instant.delay_for(1000.0), 0.0)


func test_a_blocked_way_costs_level_and_past_a_point_the_high_frequencies() -> void:
	assert_eq(SETTINGS.level_db(0.0), 0.0)
	assert_almost_eq(SETTINGS.level_db(1.0), SETTINGS.blocked_db, 0.0001)
	assert_almost_eq(SETTINGS.level_db(0.5), SETTINGS.blocked_db * 0.5, 0.0001)
	assert_false(SETTINGS.is_muffled(0.0))
	assert_false(SETTINGS.is_muffled(SETTINGS.muffle_share - 0.01))
	assert_true(SETTINGS.is_muffled(SETTINGS.muffle_share))
	assert_true(SETTINGS.is_muffled(1.0))


func test_open_air_blocks_nothing_and_a_wall_blocks_everything() -> void:
	assert_eq(_blocked(Vector3(0.0, 1.0, -10.0)), 0.0)
	add_child_autofree(SoundFixtures.wall(-5.0))
	await wait_physics_frames(2)
	assert_eq(_blocked(Vector3(0.0, 1.0, -10.0)), 1.0, "behind the wall")
	assert_eq(_blocked(Vector3(0.0, 1.0, -3.0)), 0.0, "in front of it")
	assert_eq(_blocked(Vector3(0.0, 1.0, 10.0)), 0.0, "on the listener's own side")


func test_a_sound_on_the_face_of_a_wall_is_not_blocked_by_that_wall() -> void:
	add_child_autofree(SoundFixtures.wall(-5.0))
	await wait_physics_frames(2)
	assert_eq(_blocked(Vector3(0.0, 1.6, -4.75)), 0.0, "a round striking the near face")
	assert_eq(_blocked(Vector3(3.0, 0.5, -4.75)), 0.0, "seen at a slant")
	assert_eq(_blocked(Vector3(0.0, 1.6, -5.25)), 1.0, "one striking the far face")


func test_a_sound_only_just_out_of_sight_is_only_partly_blocked() -> void:
	# The wall ends at x = 2, and the line to the source crosses it a little
	# inside that edge.
	add_child_autofree(SoundFixtures.wall(-5.0, Vector3(4.0, 20.0, 0.5)))
	await wait_physics_frames(2)
	var hidden: Vector3 = Vector3(3.7, 1.6, -10.0)
	var amount: float = _blocked(hidden)
	assert_gt(amount, 0.0, "the straight line is blocked")
	assert_lt(amount, 1.0, "but sound gets round the edge")
	assert_eq(_blocked(Vector3(0.0, 1.6, -10.0)), 1.0, "well behind it nothing gets round")


func test_a_step_behind_a_low_rise_is_as_clear_as_the_body_that_took_it() -> void:
	# On the straight line from the ear to a foot 30 m off, 1 m short of it.
	add_child_autofree(SoundFixtures.wall(-29.0, Vector3(20.0, 0.4, 0.4)))
	await wait_physics_frames(2)
	var feet: Vector3 = Vector3(0.0, 0.02, -30.0)
	assert_true(WorldRay.is_blocked(_space, LISTENER, feet), "the foot itself is hidden")
	assert_false(WorldRay.is_blocked(_space, LISTENER, feet + Vector3.UP), "the body is not")
	assert_eq(_blocked(feet), 0.0)


func test_bodies_do_not_block_sound() -> void:
	var body: StaticBody3D = SoundFixtures.wall(-5.0)
	body.collision_layer = PhysicsLayers.PLAYER_BODY | PhysicsLayers.ENEMY_BODY
	add_child_autofree(body)
	await wait_physics_frames(2)
	assert_eq(_blocked(Vector3(0.0, 1.0, -10.0)), 0.0)


func test_from_far_off_only_the_straight_line_counts() -> void:
	# A post in the way of the straight line; the lines to either side of the
	# source pass it by.
	var post: StaticBody3D = SoundFixtures.wall(-60.0, Vector3(0.2, 20.0, 0.2))
	add_child_autofree(post)
	await wait_physics_frames(2)
	var limit: float = SETTINGS.straight_line_distance
	assert_between(_blocked(LISTENER + Vector3.FORWARD * (limit - 1.0)), 0.5, 0.9, "nearer")
	assert_eq(_blocked(LISTENER + Vector3.FORWARD * (limit + 1.0)), 1.0, "farther")
	assert_eq(_blocked(LISTENER + Vector3.BACK * (limit + 1.0)), 0.0, "nothing in the way")
