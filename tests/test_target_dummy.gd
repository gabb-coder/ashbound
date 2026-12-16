extends GutTest

const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const SHORT_RESPAWN_SECONDS: float = 0.2

var _dummy: StaticBody3D
var _damageable: Damageable


func before_each() -> void:
	_dummy = DUMMY_SCENE.instantiate()
	_dummy.respawn_seconds = SHORT_RESPAWN_SECONDS
	add_child_autofree(_dummy)
	_damageable = _dummy.get_node("Damageable")


func _label_text() -> String:
	var label: Label3D = _dummy.get_node("HealthLabel")
	return label.text


func test_blocks_movement_on_the_enemy_body_layer() -> void:
	assert_eq(_dummy.collision_layer, PhysicsLayers.ENEMY_BODY)


func test_label_shows_health() -> void:
	assert_eq(_label_text(), "100")
	_damageable.set_health(39.5)
	assert_eq(_label_text(), "40")


func test_drops_when_killed() -> void:
	_damageable.set_health(0.0)
	assert_false(_dummy.get_node("Visual").visible)
	assert_eq(_dummy.collision_layer, 0, "a dropped dummy does not block movement")


func test_stands_back_up_at_full_health_after_the_delay() -> void:
	_damageable.set_health(0.0)
	await wait_seconds(SHORT_RESPAWN_SECONDS + 0.2)
	assert_true(_damageable.is_alive())
	assert_eq(_damageable.health, _damageable.max_health)
	assert_true(_dummy.get_node("Visual").visible)
	assert_eq(_dummy.collision_layer, PhysicsLayers.ENEMY_BODY)
