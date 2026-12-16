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
