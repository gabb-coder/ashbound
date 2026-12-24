extends StreamingCase
## What puts the own player back on the ground (GroundGuard): out of ground
## that has just become another world's at once, and out of any other only
## when it has plainly gone through.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")

var _player: Player
var _guard: GroundGuard


func before_each() -> void:
	super()
	stream()
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_guard = _player.get_node("GroundGuard")
	_guard.set_physics_process(false)


func test_a_player_a_new_kind_of_world_covers_is_lifted_out() -> void:
	_put_under(0.5)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), 0.5, 0.001, "pressed into the ground a little: left alone")
	EventBus.world_kind_changed.emit(GameState.WorldKind.STORY)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), -_guard.set_down_height, 0.001)


func test_so_is_one_that_another_seed_covers() -> void:
	_put_under(0.5)
	EventBus.ground_seed_changed.emit(SEED)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), -_guard.set_down_height, 0.001)


func test_one_above_the_new_ground_stays_where_it_is() -> void:
	_put_under(-1.0)
	EventBus.world_kind_changed.emit(GameState.WorldKind.STORY)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), -1.0, 0.001)
	_put_under(0.5)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), 0.5, 0.001, "and that was that")


func test_one_that_has_gone_through_is_put_back() -> void:
	_put_under(_guard.deepest + 1.0)
	_guard._physics_process(0.0)
	assert_almost_eq(_depth(), -_guard.set_down_height, 0.001)


func _put_under(depth: float) -> void:
	_player.global_position = WorldOrigin.to_local(on_ground(FAR) + Vector3.DOWN * depth)


## How far the player's feet are under the ground, m.
func _depth() -> float:
	var at: Vector3 = _player.get_world_position()
	return manager.ground_height(at) - at.y
