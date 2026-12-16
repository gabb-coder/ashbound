extends GutTest


func before_each() -> void:
	WorldOrigin.reset()


func after_all() -> void:
	WorldOrigin.reset()


func _make_followed_node(position: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.add_child(OriginShiftFollower.new())
	add_child_autofree(node)
	node.global_position = position
	return node


func test_parent_moves_opposite_to_the_shift() -> void:
	var node: Node3D = _make_followed_node(Vector3(10.0, 2.0, -4.0))
	EventBus.world_origin_shifted.emit(Vector3(600.0, 0.0, 100.0))
	assert_eq(node.global_position, Vector3(-590.0, 2.0, -104.0))


func test_world_position_is_unchanged_by_a_real_shift() -> void:
	var node: Node3D = _make_followed_node(Vector3(10.0, 2.0, -4.0))
	var world_before: Vector3 = WorldOrigin.to_world(node.global_position)
	WorldOrigin.update_origin(Vector3(WorldOrigin.shift_threshold + 50.0, 0.0, 0.0))
	assert_eq(WorldOrigin.to_world(node.global_position), world_before)


func test_freed_parent_no_longer_listens() -> void:
	var node: Node3D = _make_followed_node(Vector3.ZERO)
	node.free()
	EventBus.world_origin_shifted.emit(Vector3.ONE)
	pass_test("emitting after the node was freed raised no error")
