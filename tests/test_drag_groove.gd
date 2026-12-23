extends GutTest
## The mark somebody leaves being dragged: in pieces, each made once, and a
## new one for every haul.

var _groove: DragGroove


func before_each() -> void:
	_groove = DragGroove.new()
	add_child_autofree(_groove)


func _drag(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	var steps: int = ceili(length / 0.07)
	for step: int in steps + 1:
		_groove.trail(from.lerp(to, float(step) / steps), 4.0)


func _box(piece: MeshInstance3D) -> AABB:
	return piece.mesh.get_aabb()


func test_a_long_mark_is_many_pieces_end_to_end() -> void:
	_drag(Vector3.ZERO, Vector3(0.0, 0.0, 40.0))
	var pieces: Array[MeshInstance3D] = _groove.get_pieces()
	assert_gt(pieces.size(), 4)
	var end: float = _box(pieces[0]).position.z
	assert_almost_eq(end, 0.0, 0.01)
	for piece: MeshInstance3D in pieces:
		assert_almost_eq(_box(piece).position.z, end, 0.01, "no gap")
		assert_lt(_box(piece).size.z, 8.5)
		assert_between(_box(piece).size.x, 0.5, 0.85, "as wide as a body")
		end = _box(piece).end.z
	assert_almost_eq(end, 40.0, 0.3)


func test_only_the_newest_piece_is_made_again() -> void:
	_drag(Vector3.ZERO, Vector3(0.0, 0.0, 20.0))
	var before: Array[AABB] = []
	for piece: MeshInstance3D in _groove.get_pieces():
		before.append(_box(piece))
	_drag(Vector3(0.0, 0.0, 20.2), Vector3(0.0, 0.0, 21.0))
	var after: Array[MeshInstance3D] = _groove.get_pieces()
	assert_eq(after.size(), before.size())
	for index: int in before.size() - 1:
		assert_eq(_box(after[index]), before[index])
	assert_gt(_box(after[-1]).size.z, before[-1].size.z)


func test_nothing_joins_one_haul_to_the_next() -> void:
	_drag(Vector3.ZERO, Vector3(0.0, 0.0, 3.0))
	_groove.stop()
	_drag(Vector3(0.0, 0.0, 16.0), Vector3(0.0, 0.0, 19.0))
	var pieces: Array[MeshInstance3D] = _groove.get_pieces()
	assert_eq(pieces.size(), 2)
	assert_almost_eq(_box(pieces[0]).end.z, 3.0, 0.2)
	assert_almost_eq(_box(pieces[1]).position.z, 16.0, 0.01)
