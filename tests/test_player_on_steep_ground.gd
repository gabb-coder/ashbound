extends GutTest
## The real player on tilted slabs: a slide where it is too steep to stand,
## nothing changed where it is not, and a ledge's edge is no face.

const PLAYER_SCENE: PackedScene = preload("res://src/player/player.tscn")
const SECOND: int = 60
const SLAB: Vector3 = Vector3(60.0, 1.0, 20.0)

var _player: Player


func before_each() -> void:
	WorldOrigin.reset()


func after_each() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"sprint", &"jump"]:
		Input.action_release(action)
	WorldOrigin.reset()


## A slab through the origin that falls away `degrees` toward +x, with the
## player at rest on it, facing uphill.
func _stand_on(degrees: float) -> void:
	var turned: Basis = Basis(Vector3.FORWARD, deg_to_rad(degrees))
	_box(Transform3D(turned, turned * Vector3.DOWN * SLAB.y * 0.5), SLAB)
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0.0, 0.35 * tan(deg_to_rad(degrees)) * 0.5 + 0.1, 0.0)
	_player.rotation.y = PI * 0.5
	add_child_autofree(_player)


func _box(at: Transform3D, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var holder: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	holder.shape = box
	body.add_child(holder)
	body.transform = at
	body.set_meta(SurfaceMaterial.META_KEY, preload("res://src/world/surfaces/stone.tres"))
	add_child_autofree(body)


func _is_on_steep() -> bool:
	return _player._locomotion._ground.is_on_steep()


func test_it_stands_still_on_the_steepest_floor() -> void:
	_stand_on(41.5)
	await wait_physics_frames(SECOND / 2)
	var at: Vector3 = _player.position
	await wait_physics_frames(SECOND)
	assert_false(_is_on_steep())
	assert_almost_eq(_player.position, at, Vector3.ONE * 0.01)
	assert_eq(_player.get_movement_state().stance, PlayerStance.Kind.STAND)


func test_it_slides_down_a_face_and_keeps_to_it() -> void:
	for degrees: float in [45.0, 60.0, 72.0]:
		_stand_on(degrees)
		await wait_physics_frames(SECOND / 3)
		var off: int = 0
		for _tick: int in SECOND:
			await get_tree().physics_frame
			off += 0 if _is_on_steep() else 1
		assert_eq(off, 0, "%d degrees: never leaves it" % degrees)
		assert_true(_player.is_grounded())
		assert_eq(_player.get_movement_state().stance, PlayerStance.Kind.SLIDE)
		assert_gt(_player.position.x, 0.3)
		assert_lte(_player.velocity.length(), _player.movement_settings.steep_slide_speed + 0.01)
		for child: Node in get_children():
			if child is Node3D:
				child.free()


func test_running_and_jumping_at_a_face_does_not_climb_it() -> void:
	_stand_on(50.0)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	var highest: float = 0.0
	for tick: int in 3 * SECOND:
		if tick % 10 == 0:
			Input.action_press(&"jump")
		elif tick % 10 == 5:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		highest = maxf(highest, _player.position.y)
	assert_lt(highest, 0.8)
	assert_lt(_player.position.y, -1.0, "and it ends up lower")


func test_what_is_steeper_than_any_face_is_a_wall() -> void:
	_stand_on(80.0)
	for _tick: int in SECOND / 2:
		await get_tree().physics_frame
		assert_false(_is_on_steep())
	assert_false(_player.is_grounded())


func test_the_edge_of_a_ledge_is_no_face() -> void:
	_box(Transform3D(Basis.IDENTITY, Vector3(-5.0, -0.5, 0.0)), Vector3(10.0, 1.0, 10.0))
	_box(Transform3D(Basis.IDENTITY, Vector3(0.0, -3.5, 0.0)), Vector3(30.0, 1.0, 30.0))
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(-2.0, 0.05, 0.0)
	_player.rotation.y = -PI * 0.5
	add_child_autofree(_player)
	await wait_physics_frames(SECOND / 6)
	Input.action_press(&"move_forward")
	var touched: int = 0
	for _tick: int in 2 * SECOND:
		await get_tree().physics_frame
		touched += 1 if _is_on_steep() else 0
	assert_eq(touched, 0)
	assert_almost_eq(_player.position.y, -3.0, 0.05, "it walked off and fell")


func test_a_body_hanging_over_the_edge_of_a_ledge_is_not_on_a_face() -> void:
	_box(Transform3D(Basis.IDENTITY, Vector3(-5.0, -0.5, 0.0)), Vector3(10.0, 1.0, 10.0))
	_player = PLAYER_SCENE.instantiate()
	# The round of its base rests on the edge, which leans it out steeply.
	_player.position = Vector3(0.3, 0.05, 0.0)
	add_child_autofree(_player)
	var touched: int = 0
	for _tick: int in SECOND:
		await get_tree().physics_frame
		touched += 1 if _is_on_steep() else 0
	assert_eq(touched, 0)
	assert_lt(_player.position.y, -1.0, "it drops off")


func test_where_two_faces_meet_it_goes_on_down_the_next() -> void:
	# The first falls toward +x, the second mostly toward +z, across its way.
	var first: Basis = Basis(Vector3.FORWARD, deg_to_rad(60.0))
	_box(Transform3D(first, first * Vector3.DOWN * 0.5), Vector3(60.0, 1.0, 60.0))
	var second: Basis = Basis(Vector3.UP, deg_to_rad(-120.0)) * first
	var corner: Vector3 = Vector3(3.0, -3.0 * tan(deg_to_rad(60.0)), 0.0)
	_box(Transform3D(second, corner + second * Vector3.DOWN * 0.5), Vector3(60.0, 1.0, 60.0))
	_player = PLAYER_SCENE.instantiate()
	_player.position = Vector3(0.0, 0.4, 0.0)
	add_child_autofree(_player)
	await wait_physics_frames(3 * SECOND)
	assert_true(_player.is_grounded())
	assert_gt(_player.position.z, 1.0, "carried off by the second")
	assert_lt(_player.position.y, corner.y - 1.0, "not held where they meet")
