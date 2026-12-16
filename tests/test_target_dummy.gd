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


func _bar_fill(dummy: Node) -> float:
	var bar: MeshInstance3D = dummy.get_node("Visual/HealthBar")
	return bar.get_surface_override_material(0).get_shader_parameter(&"fill")


func _core_energy(dummy: Node) -> float:
	var core: MeshInstance3D = dummy.get_node("Visual/Core")
	return core.get_surface_override_material(0).emission_energy_multiplier


func test_health_bar_follows_health() -> void:
	assert_almost_eq(_bar_fill(_dummy), 1.0, 0.001)
	_damageable.set_health(25.0)
	assert_almost_eq(_bar_fill(_dummy), 0.25, 0.001)


func test_a_hit_flashes_the_core_and_a_heal_does_not() -> void:
	var visual: DroneFigure = _dummy.get_node("Visual")
	_damageable.set_health(60.0)
	assert_almost_eq(_core_energy(_dummy), visual.flash_energy, 0.001)
	await wait_seconds(visual.flash_seconds + 0.1)
	assert_almost_eq(_core_energy(_dummy), visual.core_energy, 0.01, "the flash fades")
	_damageable.set_health(90.0)
	assert_almost_eq(_core_energy(_dummy), visual.core_energy, 0.01)


func test_each_dummy_shows_only_its_own_health() -> void:
	var other: StaticBody3D = DUMMY_SCENE.instantiate()
	add_child_autofree(other)
	_damageable.set_health(10.0)
	assert_almost_eq(_bar_fill(_dummy), 0.1, 0.001)
	assert_almost_eq(_bar_fill(other), 1.0, 0.001)
	assert_almost_eq(_core_energy(other), other.get_node("Visual").core_energy, 0.01)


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
