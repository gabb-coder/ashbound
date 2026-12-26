extends GutTest
## Whatever ground a camera sees is among what is drawn for it.

const EYE: Vector2 = Vector2(300.0, -200.0)
const STRAY: float = 8.0
const SIDE: float = 64.0

var camera: Camera3D
var tiles: Array[TerrainTile] = []
var in_view: GroundInView


func before_each() -> void:
	camera = Camera3D.new()
	camera.fov = 60.0
	add_child_autofree(camera)
	camera.make_current()
	tiles.clear()
	var flat: PackedFloat32Array = PackedFloat32Array()
	flat.resize(TerrainTile.SIDE * TerrainTile.SIDE)
	for x: int in range(-8, 16):
		for z: int in range(-12, 8):
			var area: Rect2 = Rect2(Vector2(x, z) * SIDE, Vector2.ONE * SIDE)
			tiles.append(TerrainTile.new(area, flat, 0, GroundStreaming.new(), false))
	in_view = GroundInView.new()
	in_view.look_from(tiles, EYE, STRAY)


func test_what_is_behind_is_left_out() -> void:
	_look(Vector2.ZERO, 0.0, 0.0)
	var found: Array[TerrainTile] = in_view.tiles_for(camera, false)
	assert_lt(found.size(), tiles.size() / 2)
	assert_eq(in_view.tiles_for(camera, true).size(), tiles.size(), "or not, when all are asked for")


func test_the_nearest_come_first() -> void:
	_look(Vector2.ZERO, 0.0, 0.0)
	assert_true(in_view.tiles_for(camera, false)[0].area.has_point(EYE))


func test_put_somewhere_else_it_sees_everything_until_it_is_told() -> void:
	_look(Vector2.ZERO, 0.0, 0.0)
	in_view.tiles_for(camera, false)
	assert_false(in_view.is_out_of_date(camera))
	_look(Vector2(0.0, STRAY + 1.0), 0.0, 0.0)
	assert_true(in_view.is_out_of_date(camera))
	assert_eq(in_view.tiles_for(camera, false).size(), tiles.size())
	assert_false(in_view.is_out_of_date(camera))
	_look(Vector2.ZERO, 0.0, 0.0)
	assert_true(in_view.is_out_of_date(camera), "back again it sees less")


func test_a_glance_at_the_feet_does_not_leave_everything_drawn() -> void:
	_look(Vector2.ZERO, 0.0, -89.0)
	assert_eq(in_view.tiles_for(camera, false).size(), tiles.size())
	assert_false(in_view.is_out_of_date(camera))
	_look(Vector2.ZERO, 0.0, 0.0)
	assert_true(in_view.is_out_of_date(camera))
	in_view.tiles_for(camera, true)
	assert_false(in_view.is_out_of_date(camera), "asked for all, all it stays")


## Wherever the eye strays and however it turns, as long as the list is said
## to be good.
func test_nothing_in_the_picture_is_missing() -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 5
	var lists: int = 0
	var turn: float = 0.0
	var found: Dictionary[TerrainTile, bool] = {}
	for step: int in 400:
		turn += chance.randf_range(-6.0, 9.0)
		var off: Vector2 = Vector2.from_angle(chance.randf() * TAU) * chance.randf() * STRAY
		_look(off, turn, chance.randf_range(-89.0, 89.0) if step % 3 == 0 else chance.randf_range(-20.0, 10.0))
		if in_view.is_out_of_date(camera):
			lists += 1
			found.clear()
			for tile: TerrainTile in in_view.tiles_for(camera, false):
				found[tile] = true
		for tile: TerrainTile in tiles:
			if found.has(tile):
				continue
			for part: Vector2 in [Vector2.ZERO, Vector2.ONE, Vector2(0, 1), Vector2(1, 0), Vector2.ONE * 0.5]:
				var at: Vector2 = tile.area.position + tile.area.size * part
				if camera.is_position_in_frustum(Vector3(at.x, 0.0, at.y)):
					fail_test("step %d: %s is not there" % [step, tile.area])
					return
	assert_lt(lists, 300, "and it is not made anew for every little turn")


func _look(off: Vector2, turn: float, up: float) -> void:
	camera.position = Vector3(EYE.x + off.x, 2.0, EYE.y + off.y)
	camera.rotation_degrees = Vector3(up, turn, 0.0)
