extends GutTest
## One shadow for many things, the same as theirs were.

var root: Node3D
var box: CSGBox3D
var ball: MeshInstance3D


func before_each() -> void:
	root = Node3D.new()
	root.position = Vector3(900.0, 0.0, -300.0)
	add_child_autofree(root)
	var holder: Node3D = Node3D.new()
	holder.position = Vector3(0.0, 2.0, 0.0)
	root.add_child(holder)
	box = CSGBox3D.new()
	box.size = Vector3(2.0, 4.0, 6.0)
	box.position = Vector3(10.0, 0.0, 0.0)
	holder.add_child(box)
	ball = MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.position = Vector3(-5.0, 0.0, 0.0)
	root.add_child(ball)


func test_all_of_them_are_in_it_where_they_stand() -> void:
	var mesh: ArrayMesh = JoinedShadow.joined([box, ball], root)
	assert_eq(mesh.get_faces().size() / 3, 12 + ball.mesh.get_faces().size() / 3)
	var room: AABB = AABB(Vector3(9.0, 0.0, -3.0), box.size).merge(AABB(Vector3(-5.5, -0.5, -0.5), Vector3.ONE))
	assert_almost_eq(mesh.get_aabb().position, room.position, Vector3.ONE * 0.001)
	assert_almost_eq(mesh.get_aabb().end, room.end, Vector3.ONE * 0.001)
	assert_eq(mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_NORMAL, 0, "nothing but where it is")


func test_what_casts_nothing_is_left_out() -> void:
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	assert_eq(JoinedShadow.joined([box, ball], root).get_faces().size() / 3, 12)
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	assert_null(JoinedShadow.joined([box, ball], root))


func test_only_the_one_casts_from_then_on() -> void:
	var shadow: JoinedShadow = JoinedShadow.instead_of([box, ball], JoinedShadow.joined([box, ball], root))
	root.add_child(shadow)
	assert_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for figure: GeometryInstance3D in [box, ball]:
		assert_eq(figure.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(figure.visible)


## The level's own blocks: all that stand there, and none that moves.
func test_the_levels_blocks_cast_as_one() -> void:
	var level: Node3D = autofree((load("res://src/world/sandbox.tscn") as PackedScene).instantiate())
	var given: Array[GeometryInstance3D] = (level.get_node(^"LevelShadow") as LevelShadow).blocks
	var blocks: Array[Node] = level.find_children("*", "CSGBox3D", true, false).filter(
		func(node: Node) -> bool: return not node.is_in_group(&"arena_ground")
	)
	assert_eq(given.size(), blocks.size())
	assert_gt(blocks.size(), 10)
	for block: Node in blocks:
		assert_true(given.has(block), str(block.name))


## A drone casts with two meshes: its foot stays while the rest rocks.
func test_a_drone_casts_in_two_parts() -> void:
	var drone: DroneFigure = (load("res://src/enemies/drone_figure.tscn") as PackedScene).instantiate()
	add_child_autofree(drone)
	var casting: Array[Node] = drone.find_children("*", "GeometryInstance3D", true, false).filter(
		func(node: Node) -> bool: return node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	assert_eq(casting.size(), 2)
	assert_true(casting.has(drone.get_node(^"Base")))
	assert_almost_eq((casting[1] as MeshInstance3D).mesh.get_aabb().end.y, 1.86, 0.01, "to the top of its fin")
