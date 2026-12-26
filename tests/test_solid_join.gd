extends GutTest
## Many boxes made into few: the same space is solid afterwards as before, and
## what is no part of a wall is left alone.

const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const WOOD: SurfaceMaterial = preload("res://src/world/surfaces/wood.tres")
const PLAN: SceneryArrangement = preload("res://src/world/yard/yard_plan.tres")
const PROBES: int = 4000
## A probe this near to a face may lie on either side of it, m.
const EDGE: float = 0.06


func test_a_wall_with_windows_is_one_box_under_them_and_one_over_them() -> void:
	var wall: Array[ScenerySolid] = []
	for index: int in 4:
		wall.append(_box(Vector3(index * 4.0, 1.5, 0.0), Vector3(2.0, 3.0, 0.6)))
	for index: int in 3:
		wall.append(_box(Vector3(index * 4.0 + 2.0, 0.65, 0.0), Vector3(2.0, 1.3, 0.6)))
		wall.append(_box(Vector3(index * 4.0 + 2.0, 2.75, 0.0), Vector3(2.0, 0.5, 0.6)))
	var joined: Array[ScenerySolid] = SolidJoin.joined(wall)
	assert_eq(joined.size(), 6, "under, over, and four between")
	_assert_same(wall, joined)


func test_walls_that_lean_differ_or_stand_apart_are_left_alone() -> void:
	var first: ScenerySolid = _box(Vector3(0.0, 1.0, 0.0), Vector3(2.0, 2.0, 0.6))
	var next: Vector3 = Vector3(2.0, 1.0, 0.0)
	var size: Vector3 = Vector3(2.0, 2.0, 0.6)
	assert_eq(SolidJoin.joined([first, _box(next, size)]).size(), 1, "side by side")
	assert_eq(SolidJoin.joined([first, _box(next, size, WOOD)]).size(), 2, "of wood")
	assert_eq(SolidJoin.joined([first, _box(next + Vector3.BACK * 0.1, size)]).size(), 2, "behind")
	assert_eq(SolidJoin.joined([first, _box(next + Vector3.RIGHT * 0.2, size)]).size(), 2, "apart")
	assert_eq(SolidJoin.joined([first, _box(next, Vector3(2.0, 2.0, 0.9))]).size(), 2, "thicker")
	var leaning: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis(Vector3.BACK, 0.05), next), size * 0.5, STONE
	)
	var both: Array[ScenerySolid] = SolidJoin.joined([first, leaning])
	assert_eq(both.size(), 2, "leaning")
	assert_has(both, leaning)


func test_a_gap_to_climb_through_stays_a_box_of_its_own() -> void:
	var joined: Array[ScenerySolid] = SolidJoin.joined([
		_box(Vector3(0.0, 1.4, 0.0), Vector3(4.0, 2.8, 0.6)),
		_box(Vector3(4.0, 0.45, 0.0), Vector3(4.0, 0.9, 0.6)),
		_box(Vector3(8.0, 1.4, 0.0), Vector3(4.0, 2.8, 0.6)),
	])
	assert_eq(joined.size(), 3)


func test_the_yard_is_as_solid_in_fewer_boxes() -> void:
	var all: Array[ScenerySolid] = []
	for piece: SceneryPiece in PLAN.pieces():
		all.append_array(SceneryKit.solids(piece))
	var joined: Array[ScenerySolid] = SolidJoin.joined(all)
	assert_lt(joined.size(), all.size())
	_assert_same(all, joined)
	assert_eq(SolidJoin.joined(joined).size(), joined.size(), "done in one go")


func _box(
	middle: Vector3, size: Vector3, surface: SurfaceMaterial = STONE
) -> ScenerySolid:
	return ScenerySolid.make(Transform3D(Basis.IDENTITY, middle), size * 0.5, surface)


## Probes both round the faces of each: what is in one is in the other.
func _assert_same(before: Array[ScenerySolid], after: Array[ScenerySolid]) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var differ: PackedVector3Array = PackedVector3Array()
	var inside: int = 0
	for index: int in PROBES:
		var of: Array[ScenerySolid] = before if index % 2 == 0 else after
		var by: ScenerySolid = of[rng.randi() % of.size()]
		var at: Vector3 = by.at * (by.half * Vector3(
			rng.randf_range(-1.2, 1.2), rng.randf_range(-1.1, 1.1), rng.randf_range(-1.1, 1.1)
		))
		var is_in: bool = _is_in(before, at, 0.0)
		inside += int(is_in)
		if is_in != _is_in(after, at, 0.0):
			if not (_is_in(before, at, EDGE) and _is_in(after, at, EDGE)):
				differ.append(at)
	assert_between(inside, PROBES / 3, PROBES - 1)
	assert_eq(differ, PackedVector3Array())


func _is_in(solids: Array[ScenerySolid], at: Vector3, slack: float) -> bool:
	for solid: ScenerySolid in solids:
		var out: Vector3 = (solid.at.affine_inverse() * at).abs() - solid.half
		if maxf(out.x, maxf(out.y, out.z)) < slack:
			return true
	return false
