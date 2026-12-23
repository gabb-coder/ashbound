extends StoryLevelCase
## A lid left lying far out is beside the sledge again once nobody is near
## it: StrayLids, in the real yard.

const GUEST: int = 77
const FAR: Vector3 = Vector3(640.0, 0.0, -300.0)
const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")

var _stray: StrayLids


func before_each() -> void:
	super()
	_stray = _level.get_node("StrayLids")
	_stray.set_physics_process(false)


func _lid_at(index: int) -> Vector3:
	return WorldOrigin.to_world(_lid(index).global_position)


func _sledge_at() -> Vector3:
	return WorldOrigin.to_world(_level.get_place(&"sledge").global_position)


## `seconds` go by, looked after every second.
func _wait_on(seconds: float) -> void:
	for _second: int in roundi(seconds):
		_stray.look_after(1.0)


func test_a_lid_lost_with_a_guest_is_found_beside_the_sledge() -> void:
	Story.set_carry(&"lid.b", GUEST, Vector3.ZERO, 0.0)
	GameState.set_player_position(GUEST, FAR)
	EventBus.player_left.emit(GUEST)
	GameState.clear_player_position(GUEST)
	assert_almost_eq(_lid_at(1), FAR, Vector3.ONE * 0.1)
	_wait_on(FEEL.stray_seconds - 1.0)
	assert_almost_eq(_lid_at(1), FAR, Vector3.ONE * 0.1, "not yet")
	_wait_on(1.0)
	assert_between(_lid_at(1).distance_to(_sledge_at()), 1.0, 2.5)
	assert_eq(_lid(1).get_place().kind, LidPlace.Kind.GROUND)
	assert_true(_lid(1).get_holdable().is_open_to.call(ME), "to be taken again")


func test_it_comes_back_wherever_the_origin_is() -> void:
	Story.set_carry(&"lid.a", 0, FAR, 0.0)
	assert_true(WorldOrigin.update_origin(Vector3(1024.0, 0.0, 0.0)))
	await wait_physics_frames(2)
	_wait_on(FEEL.stray_seconds)
	assert_between(_lid_at(0).distance_to(_sledge_at()), 1.0, 2.5)


func test_one_with_somebody_near_or_carrying_it_stays() -> void:
	var player: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	player.set_physics_process(false)
	player.global_position = FAR + Vector3(FEEL.stray_company - 1.0, 0.0, 0.0)
	Story.set_carry(&"lid.a", 0, FAR, 0.0)
	Story.set_carry(&"lid.b", GUEST, FAR, 0.0)
	_wait_on(3.0 * FEEL.stray_seconds)
	assert_almost_eq(_lid_at(0), FAR, Vector3.ONE * 0.1)
	assert_eq(Story.carried_by(GUEST), &"lid.b")
	player.global_position = Vector3.ZERO
	_wait_on(FEEL.stray_seconds)
	assert_between(_lid_at(0).distance_to(_sledge_at()), 1.0, 2.5)


func test_one_in_the_yard_lies_where_it_was_put() -> void:
	Story.set_carry(&"lid.a", 0, Vector3(-20.0, 0.0, -60.0), 0.0)
	_wait_on(3.0 * FEEL.stray_seconds)
	assert_almost_eq(_lid_at(0), Vector3(-20.0, 0.0, -60.0), Vector3.ONE * 0.1)
	assert_eq(_lid(1).get_place().kind, LidPlace.Kind.SLEDGE)


func test_the_places_beside_the_sledge_are_free_and_apart() -> void:
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	var spots: Array[Vector3] = []
	for index: int in _level.get_lid_count():
		var at: Vector3 = _level.get_sledge().get_spot(index).global_position
		for spot: Vector3 in spots:
			assert_gt(at.distance_to(spot), LidMesh.HALF_WIDTH)
		spots.append(at)
		var hit: Dictionary = WorldRay.cast(space, at + Vector3.UP * 2.0, at + Vector3.DOWN)
		assert_almost_eq(hit["position"] as Vector3, at, Vector3.ONE * 0.05, "open ground")
