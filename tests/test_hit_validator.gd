extends GutTest

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
const DUMMY_DISTANCE: float = 10.0
const EYE_HEIGHT: float = 1.6

var _head: Hitbox
var _body: Hitbox
var _origin: Vector3 = Vector3(0.0, EYE_HEIGHT, 0.0)


func before_each() -> void:
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	dummy.global_position = Vector3(0.0, 0.0, -DUMMY_DISTANCE)
	var damageable: Damageable = dummy.get_node("Damageable")
	_head = damageable.get_hitboxes(&"head")[0]
	_body = damageable.get_hitboxes(&"body")[0]
	await wait_physics_frames(2)


func _aim_at(hitbox: Hitbox, from: Vector3 = _origin) -> Vector3:
	return from.direction_to(hitbox.global_position)


func _add_wall(distance: float) -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.0, 6.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = PhysicsLayers.WORLD
	wall.position = Vector3(0.0, 1.0, -distance)
	add_child_autofree(wall)
	await wait_physics_frames(2)


func _verdict(hitbox: Hitbox, origin: Vector3, direction: Vector3) -> HitValidator.Verdict:
	return HitValidator.validate(hitbox, origin, direction, RIFLE)


## A copy of the rifle whose rounds are slow enough to see fall.
func _slow_rifle(muzzle_velocity: float) -> WeaponData:
	var slow: WeaponData = RIFLE.duplicate()
	slow.muzzle_velocity = muzzle_velocity
	slow.drag = 0.0
	return slow


func test_accepts_a_clear_shot() -> void:
	assert_eq(_verdict(_head, _origin, _aim_at(_head)), HitValidator.Verdict.ACCEPTED)
	assert_eq(_verdict(_body, _origin, _aim_at(_body)), HitValidator.Verdict.ACCEPTED)


func test_accepts_a_shot_that_grazes_within_tolerance() -> void:
	var near_miss: Vector3 = _head.global_position + Vector3(_head.radius + 0.3, 0.0, 0.0)
	assert_eq(
		_verdict(_head, _origin, _origin.direction_to(near_miss)), HitValidator.Verdict.ACCEPTED
	)


func test_rejects_aim_that_is_well_off_the_hitbox() -> void:
	var wide: Vector3 = _head.global_position + Vector3(3.0, 0.0, 0.0)
	assert_eq(_verdict(_head, _origin, _origin.direction_to(wide)), HitValidator.Verdict.OFF_AIM)


func test_rejects_a_shot_fired_away_from_the_target() -> void:
	assert_eq(_verdict(_head, _origin, -_aim_at(_head)), HitValidator.Verdict.OFF_AIM)


func test_rejects_beyond_weapon_range() -> void:
	var far: Vector3 = _origin + Vector3(0.0, 0.0, RIFLE.max_range + 20.0)
	assert_eq(_verdict(_head, far, _aim_at(_head, far)), HitValidator.Verdict.OUT_OF_RANGE)


func test_rejects_when_world_geometry_blocks_the_shot() -> void:
	await _add_wall(DUMMY_DISTANCE / 2.0)
	assert_eq(_verdict(_head, _origin, _aim_at(_head)), HitValidator.Verdict.NO_LINE_OF_SIGHT)


func test_wall_behind_the_target_does_not_block() -> void:
	await _add_wall(DUMMY_DISTANCE + 3.0)
	assert_eq(_verdict(_head, _origin, _aim_at(_head)), HitValidator.Verdict.ACCEPTED)


func test_rejects_direction_that_is_not_a_unit_vector() -> void:
	assert_eq(_verdict(_head, _origin, _aim_at(_head) * 5.0), HitValidator.Verdict.BAD_VECTOR)
	assert_eq(_verdict(_head, _origin, Vector3.ZERO), HitValidator.Verdict.BAD_VECTOR)


func test_rejects_non_finite_vectors() -> void:
	assert_eq(_verdict(_head, Vector3(NAN, 0.0, 0.0), _aim_at(_head)), HitValidator.Verdict.BAD_VECTOR)
	assert_eq(_verdict(_head, _origin, Vector3(INF, 0.0, 0.0)), HitValidator.Verdict.BAD_VECTOR)


func test_the_round_is_flown_not_drawn_as_a_straight_line() -> void:
	# At 40 m/s the round takes a quarter of a second to cover 10 m and falls
	# about 0.3 m on the way: aimed straight at the head it passes under it.
	var slow: WeaponData = _slow_rifle(40.0)
	var straight: Vector3 = _aim_at(_head)
	var tolerance: float = _head.radius + HitValidator.AIM_TOLERANCE
	var fall: float = 0.5 * slow.gravity * pow(DUMMY_DISTANCE / 40.0, 2.0)
	var over_the_top: Vector3 = _head.global_position + Vector3.UP * (tolerance + 0.2)
	assert_gt(fall, 0.25)
	assert_eq(
		HitValidator.validate(_head, _origin, straight, slow), HitValidator.Verdict.ACCEPTED,
		"a small fall is within tolerance",
	)
	assert_eq(
		HitValidator.validate(_head, _origin, _origin.direction_to(over_the_top), RIFLE),
		HitValidator.Verdict.OFF_AIM, "a fast round aimed over the head goes over it",
	)
	var lob: Vector3 = _origin.direction_to(over_the_top + Vector3.UP * (fall - 0.3))
	assert_eq(
		HitValidator.validate(_head, _origin, lob, slow), HitValidator.Verdict.ACCEPTED,
		"a slow one aimed higher still falls onto it",
	)


func test_a_wall_the_falling_round_would_strike_blocks_it() -> void:
	# A low wall half way: the straight line to the head clears its top, but a
	# slow round has fallen below it by then.
	var slow: WeaponData = _slow_rifle(25.0)
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(6.0, 1.45, 0.3)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = PhysicsLayers.WORLD
	wall.position = Vector3(0.0, 0.725, -DUMMY_DISTANCE / 2.0)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	var level: Vector3 = _aim_at(_head)
	assert_eq(_verdict(_head, _origin, level), HitValidator.Verdict.ACCEPTED, "the rifle clears it")
	assert_eq(
		HitValidator.validate(_head, _origin, level, slow), HitValidator.Verdict.NO_LINE_OF_SIGHT
	)


func test_a_claim_that_arrives_before_the_round_could_is_refused() -> void:
	var slow: WeaponData = _slow_rifle(20.0)
	var aim: Vector3 = _origin.direction_to(_body.global_position + Vector3.UP * 0.6)
	var flight: float = DUMMY_DISTANCE / 20.0
	assert_eq(
		HitValidator.validate(_body, _origin, aim, slow, 0.05), HitValidator.Verdict.TOO_EARLY
	)
	assert_eq(
		HitValidator.validate(_body, _origin, aim, slow, flight), HitValidator.Verdict.ACCEPTED
	)


func test_fire_times_from_the_future_or_the_distant_past_are_implausible() -> void:
	assert_true(HitValidator.is_fire_time_plausible(0.0))
	assert_true(HitValidator.is_fire_time_plausible(0.4))
	assert_true(HitValidator.is_fire_time_plausible(-HitValidator.CLOCK_TOLERANCE * 0.5))
	assert_false(HitValidator.is_fire_time_plausible(-HitValidator.CLOCK_TOLERANCE * 2.0))
	var stale: float = Ballistics.MAX_FLIGHT_SECONDS + HitValidator.MAX_CLAIM_DELAY + 0.5
	assert_false(HitValidator.is_fire_time_plausible(stale))
	assert_false(HitValidator.is_fire_time_plausible(NAN))
