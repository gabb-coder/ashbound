extends GutTest

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")

var _dummy: Node3D
var _damageable: Damageable


func before_each() -> void:
	WorldOrigin.reset()
	_dummy = DUMMY_SCENE.instantiate()
	add_child_autofree(_dummy)
	_damageable = _dummy.get_node("Damageable")


func after_all() -> void:
	WorldOrigin.reset()


func test_starts_alive_at_full_health() -> void:
	assert_eq(_damageable.health, _damageable.max_health)
	assert_true(_damageable.is_alive())


func test_set_health_reports_the_change() -> void:
	watch_signals(_damageable)
	_damageable.set_health(40.0)
	assert_eq(_damageable.health, 40.0)
	assert_signal_emitted_with_parameters(_damageable, "health_changed", [40.0, 100.0])
	assert_signal_not_emitted(_damageable, "died")


func test_health_is_clamped() -> void:
	_damageable.set_health(-50.0)
	assert_eq(_damageable.health, 0.0)
	_damageable.set_health(500.0)
	assert_eq(_damageable.health, _damageable.max_health)


func test_died_and_revived_fire_once_per_transition() -> void:
	watch_signals(_damageable)
	_damageable.set_health(0.0)
	_damageable.set_health(0.0)
	assert_false(_damageable.is_alive())
	assert_signal_emit_count(_damageable, "died", 1)
	_damageable.set_health(10.0)
	_damageable.set_health(20.0)
	assert_signal_emit_count(_damageable, "revived", 1)


func test_registers_with_combat_while_in_the_tree() -> void:
	var target_id: int = _damageable.target_id
	assert_ne(target_id, 0)
	assert_eq(Combat.get_target(target_id), _damageable)
	_dummy.free()
	assert_null(Combat.get_target(target_id))


func test_two_targets_get_different_ids() -> void:
	var other: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(other)
	assert_ne(other.get_node("Damageable").target_id, _damageable.target_id)


func test_hitboxes_are_found_by_zone() -> void:
	var head: Array[Hitbox] = _damageable.get_hitboxes(&"head")
	assert_eq(head.size(), 1)
	assert_eq(head[0].damage_multiplier, 2.0)
	assert_eq(_damageable.get_hitboxes(&"body").size(), 1)
	assert_eq(_damageable.get_hitboxes(&"tail").size(), 0)


func test_hitboxes_are_on_the_hitbox_layer_only_while_alive() -> void:
	var head: Hitbox = _damageable.get_hitboxes(&"head")[0]
	assert_eq(head.collision_layer, PhysicsLayers.HITBOX)
	assert_eq(head.collision_mask, 0)
	_damageable.set_health(0.0)
	assert_eq(head.collision_layer, 0)
	_damageable.set_health(100.0)
	assert_eq(head.collision_layer, PhysicsLayers.HITBOX)


func test_world_position_accounts_for_the_origin_offset() -> void:
	_dummy.global_position = Vector3(3.0, 0.0, -4.0)
	WorldOrigin.offset = Vector3i(1000, 0, 0)
	assert_eq(_damageable.get_world_position(), Vector3(1003.0, 0.0, -4.0))


func test_catching_up_takes_on_the_health_without_dying_or_reviving() -> void:
	watch_signals(_damageable)
	_damageable.catch_up(0.0)
	assert_false(_damageable.is_alive())
	assert_signal_emitted(_damageable, "caught_up")
	assert_signal_emitted_with_parameters(_damageable, "health_changed", [0.0, 100.0])
	assert_signal_not_emitted(_damageable, "died")
	_damageable.catch_up(60.0)
	assert_true(_damageable.is_alive())
	assert_signal_not_emitted(_damageable, "revived")


func test_late_joiners_are_caught_up_by_default() -> void:
	assert_true(_damageable.catch_up_on_join)


func test_all_hitboxes_come_in_add_order_with_their_channels() -> void:
	var hitboxes: Array[Hitbox] = _damageable.get_all_hitboxes()
	assert_eq(hitboxes.size(), 2)
	assert_eq(hitboxes[0], _dummy.get_node("BodyHitbox"))
	assert_eq(hitboxes[1], _dummy.get_node("HeadHitbox"))
	for channel: int in hitboxes.size():
		assert_eq(hitboxes[channel].channel, channel)
	hitboxes.clear()
	assert_eq(_damageable.get_all_hitboxes().size(), 2, "a copy, not the list itself")


func test_a_target_found_down_cannot_be_struck_until_it_is_up() -> void:
	var head: Hitbox = _damageable.get_hitboxes(&"head")[0]
	_damageable.catch_up(0.0)
	assert_eq(head.collision_layer, 0, "found down")
	_damageable.catch_up(30.0)
	assert_eq(head.collision_layer, PhysicsLayers.HITBOX, "found up again")
	_damageable.set_health(0.0)
	_damageable.catch_up(0.0)
	assert_eq(head.collision_layer, 0)
	_damageable.set_health(100.0)
	assert_eq(head.collision_layer, PhysicsLayers.HITBOX, "revived as before")


func test_targets_are_called_target_unless_named() -> void:
	assert_eq(_damageable.display_name, "TARGET", "the dummies keep the name they had")
	var named: Node3D = TargetFixtures.target({&"body": 1.0}, "ASHMAW")
	add_child_autofree(named)
	assert_eq(TargetFixtures.damageable_of(named).display_name, "ASHMAW")


func test_a_zone_is_critical_when_its_hits_do_more_than_base_damage() -> void:
	assert_true(_damageable.is_critical_zone(&"head"), "the dummies' head is x2.0")
	assert_false(_damageable.is_critical_zone(&"body"), "their body is x1.0")
	assert_false(_damageable.is_critical_zone(&"tail"), "a zone it does not have")
	var beast: Node3D = TargetFixtures.target({&"throat": 2.5, &"head": 1.0, &"body": 1.0})
	add_child_autofree(beast)
	var damageable: Damageable = TargetFixtures.damageable_of(beast)
	assert_true(damageable.is_critical_zone(&"throat"))
	assert_false(damageable.is_critical_zone(&"head"), "a head that takes base damage")
	assert_false(damageable.is_critical_zone(&"body"))
	TargetFixtures.add_hitbox(beast, &"plate", 0.5)
	assert_false(damageable.is_critical_zone(&"plate"), "less than base damage")
	TargetFixtures.add_hitbox(beast, &"body", 1.5)
	assert_true(damageable.is_critical_zone(&"body"), "any hitbox of the zone counts")
