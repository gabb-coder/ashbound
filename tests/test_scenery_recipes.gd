extends GutTest
## The small places the kit is put together into: each keeps within its
## circle, costs what a place may cost, is to be seen from afar, can be walked
## out of, and is not the copy of the next.

const SEEDS: int = 24
## What one place may cost at most.
const MOST_PIECES: int = 120
const MOST_TRIANGLES: int = 12000
const MOST_MATERIALS: int = 4
## Where there were gardens there is the bark of trees besides.
const WITH_TREES: Array[StringName] = [&"house", &"farmstead", &"hamlet"]
## And where sacks lie by cut stone there is one more: stone was cloth once.
const WITH_SACKS: Array[StringName] = [&"granary", &"mill", &"lime_kiln"]
const MOST_PLAIN: int = 300
## A hamlet is a dozen places in one, and there is not one in every square
## kilometre: it may cost this many times as much.
const MUCH: Dictionary[StringName, float] = {&"hamlet": 3.6, &"farmstead": 1.15}
## Every place in the open land has something upright at least this high, m;
## but the cairn, which stands on a hilltop.
const UPRIGHT: float = 7.0
const NO_UPRIGHT: Array[StringName] = [&"cairn"]
const OPEN_LAND: float = 28.0
## Somebody who walks: how wide, and between which heights walls stop him, m.
const HALF_WIDE: float = 0.4
const STEPPED_OVER: float = 0.5
const HEAD: float = 1.8
const CELL: float = 0.25
## A corner between stones may be closed off; a place to stand may not, m2.
const LARGEST_POCKET: float = 1.0


func test_a_place_lies_within_its_circle() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		var radius: float = SceneryRecipes.radius(kind)
		assert_lte(radius, OPEN_LAND, kind)
		var out: float = 0.0
		var solid_out: float = 0.0
		for from_seed: int in SEEDS:
			for piece: SceneryPiece in SceneryRecipes.make(kind, from_seed):
				var middle: float = Vector2(piece.at.origin.x, piece.at.origin.z).length()
				out = maxf(out, middle + SceneryKit.radius(piece))
				for solid: ScenerySolid in SceneryKit.solids(piece):
					for corner: int in 8:
						var end: Vector3 = _box(solid).get_endpoint(corner)
						solid_out = maxf(solid_out, Vector2(end.x, end.z).length())
		assert_lte(out, radius, kind)
		assert_lte(solid_out, radius, "all that is solid of a %s" % kind)


func test_a_place_costs_no_more_than_a_place_may() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		for from_seed: int in SEEDS:
			var pieces: Array[SceneryPiece] = SceneryRecipes.make(kind, from_seed)
			var materials: Dictionary[StringName, int] = {}
			var triangles: int = 0
			for piece: SceneryPiece in pieces:
				var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
				for id: StringName in arrays:
					materials[id] = 1
					triangles += arrays[id][Mesh.ARRAY_INDEX].size() / 3
			var what: String = "%s %d" % [kind, from_seed]
			assert_lte(pieces.size(), roundi(MOST_PIECES * MUCH.get(kind, 1.0)), what)
			assert_lte(triangles, roundi(MOST_TRIANGLES * MUCH.get(kind, 1.0)), what)
			var most: int = MOST_MATERIALS + int(WITH_TREES.has(kind) or WITH_SACKS.has(kind))
			assert_lte(materials.size(), most, "%s %s" % [what, materials.keys()])


func test_every_place_in_the_open_land_is_to_be_seen_from_afar() -> void:
	for kind: StringName in SceneryRecipes.HILL_KINDS:
		if NO_UPRIGHT.has(kind):
			continue
		for from_seed: int in SEEDS:
			var top: float = 0.0
			for piece: SceneryPiece in SceneryRecipes.make(kind, from_seed):
				for solid: ScenerySolid in SceneryKit.solids(piece):
					top = maxf(top, _box(solid).end.y)
			assert_gte(top, UPRIGHT, "%s %d" % [kind, from_seed])


func test_the_same_seed_makes_the_same_place_and_the_next_another() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		var looks: Dictionary[String, int] = {}
		for from_seed: int in 10:
			var one: String = _told(SceneryRecipes.make(kind, from_seed))
			assert_eq(one, _told(SceneryRecipes.make(kind, from_seed)), kind)
			looks[one] = 1
		assert_eq(looks.size(), 10, "ten %s side by side" % kind)


func test_places_are_whole_damaged_and_ruined_and_turned_both_ways() -> void:
	var counts: Array[int] = [0, 0, 0]
	var mirrored: int = 0
	var many: int = 1000
	for from_seed: int in many:
		var place: KitPlace = KitPlace.new(&"sheepfold", from_seed)
		counts[place.state] += 1
		mirrored += int(place._is_mirrored)
	assert_almost_eq(counts[KitPlace.State.WHOLE] / float(many), 0.2, 0.05)
	assert_almost_eq(counts[KitPlace.State.DAMAGED] / float(many), 0.5, 0.05)
	assert_almost_eq(counts[KitPlace.State.RUIN] / float(many), 0.3, 0.05)
	assert_almost_eq(mirrored / float(many), 0.5, 0.05)


func test_a_mirrored_place_keeps_every_face_outward() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		for from_seed: int in 6:
			for piece: SceneryPiece in SceneryRecipes.make(kind, from_seed):
				var turn: Basis = piece.at.basis
				assert_almost_eq(turn.determinant(), 1.0, 0.001, kind)
				assert_true(turn.is_conformal(), kind)


func test_nobody_can_be_shut_in_anywhere() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		for from_seed: int in 9:
			var pocket: float = _largest_pocket(
				SceneryRecipes.make(kind, from_seed), SceneryRecipes.radius(kind)
			)
			assert_lte(pocket, LARGEST_POCKET, "%s %d" % [kind, from_seed])


func test_a_place_made_in_small_steps_is_the_same_place() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		var site: ScenerySite = ScenerySite.new()
		site.kind = kind
		site.from_seed = 5
		SceneryKit.forget()
		var making: SitePieces = SitePieces.new(site)
		assert_false(making.step(), "not all at once")
		while not making.step():
			assert_true(making.pieces.is_empty(), "only when it is whole")
		assert_true(making.is_done())
		var whole: Array[SceneryPiece] = site.pieces()
		assert_eq(making.pieces.size(), whole.size(), kind)
		for index: int in whole.size():
			assert_eq(making.pieces[index].module, whole[index].module, kind)
			assert_eq(making.pieces[index].at, whole[index].at, kind)


func test_what_the_wind_moves_is_left_to_others_near_by_but_not_far_off() -> void:
	var still: SceneryPiece = SceneryPiece.make(&"wall", Transform3D.IDENTITY)
	var loose: SceneryPiece = SceneryPiece.make(
		&"door", Transform3D(Basis.IDENTITY, Vector3(9.0, 0.0, 0.0))
	)
	var joined: SiteMesh = SiteMesh.new([still, loose] as Array[SceneryPiece])
	joined.moving = [loose]
	joined.finish()
	assert_false(joined.near_meshes().has(SceneryMaterials.TIMBER))
	assert_lt(joined.shadow_mesh().get_aabb().end.x, 5.0)
	assert_gt(joined.far_mesh().get_aabb().end.x, 8.0)


func test_a_place_is_joined_in_small_steps_into_few_meshes() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		var pieces: Array[SceneryPiece] = SceneryRecipes.make(kind, 3)
		var triangles: Dictionary[StringName, int] = {}
		for piece: SceneryPiece in pieces:
			var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
			for id: StringName in arrays:
				triangles[id] = triangles.get(id, 0) + arrays[id][Mesh.ARRAY_INDEX].size()
		var joined: SiteMesh = SiteMesh.new(pieces)
		var steps: int = 1
		while not joined.step():
			steps += 1
		# The shadow is put in order first, and then together box by box.
		var boxes: int = joined.most_plain_triangles / KitMesh.TRIANGLES_OF_A_BOX
		var shadow: int = 1 + ceili(float(boxes) / SiteMesh.BOXES_PER_STEP)
		assert_lte(steps, pieces.size() + triangles.size() + shadow, "one thing at a time")
		assert_eq(joined.near_meshes().size(), triangles.size(), kind)
		for id: StringName in triangles:
			var mesh: ArrayMesh = joined.near_meshes()[id]
			assert_eq(mesh.surface_get_array_index_len(0), triangles[id], kind)
			assert_eq(mesh.surface_get_material(0), SceneryMaterials.of(id))
		for plain: ArrayMesh in [joined.far_mesh(), joined.shadow_mesh()]:
			if plain != null:
				assert_eq(plain.get_surface_count(), 1)
				assert_lte(plain.surface_get_array_index_len(0) / 3, MOST_PLAIN, kind)


func test_joined_pieces_stand_where_each_of_them_stood() -> void:
	var turn: Basis = Basis.from_euler(Vector3(0.3, 1.1, -0.4))
	var pieces: Array[SceneryPiece] = [
		SceneryPiece.make(&"box", Transform3D(turn, Vector3(3.0, 1.0, -2.0)), Vector3(1.0, 2.0, 0.5)),
		SceneryPiece.make(&"box", Transform3D(turn, Vector3(-3.0, 0.0, 5.0)), Vector3.ONE),
	]
	var joined: SiteMesh = SiteMesh.new(pieces)
	joined.finish()
	var made: Array = joined.near_meshes()[SceneryMaterials.MASONRY].surface_get_arrays(0)
	var first: int = 0
	for piece: SceneryPiece in pieces:
		var own: Array = SceneryKit.arrays(piece)[SceneryMaterials.MASONRY]
		var count: int = own[Mesh.ARRAY_VERTEX].size()
		for index: int in range(0, count, 5):
			var at: Vector3 = made[Mesh.ARRAY_VERTEX][first + index]
			assert_almost_eq(at, piece.at * own[Mesh.ARRAY_VERTEX][index], Vector3.ONE * 0.001)
			var tangent: Vector3 = _tangent(made, first + index)
			var wanted: Vector3 = turn * _tangent(own, index)
			assert_almost_eq(tangent, wanted, Vector3.ONE * 0.01)
		first += count


func _tangent(arrays: Array, index: int) -> Vector3:
	var all: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	return Vector3(all[index * 4], all[index * 4 + 1], all[index * 4 + 2])


func _box(solid: ScenerySolid) -> AABB:
	return solid.at * AABB(-solid.half, solid.half * 2.0)


func _told(pieces: Array[SceneryPiece]) -> String:
	var told: PackedStringArray = PackedStringArray()
	for piece: SceneryPiece in pieces:
		told.append("%s %s %s %d %.4f" % [
			piece.module, piece.at, piece.size, piece.variety, piece.burn
		])
	return "\n".join(told)


## The largest piece of ground that nobody could walk out of, m2.
func _largest_pocket(pieces: Array[SceneryPiece], radius: float) -> float:
	var side: int = ceili((radius + 2.0) * 2.0 / CELL)
	var state: PackedByteArray = PackedByteArray()
	state.resize(side * side)
	for piece: SceneryPiece in pieces:
		for solid: ScenerySolid in SceneryKit.solids(piece):
			var box: AABB = _box(solid)
			if box.end.y > STEPPED_OVER - 0.01 and box.position.y < HEAD:
				_block(state, side, solid)
	var largest: int = 0
	_flood(state, side, 0)
	for cell: int in state.size():
		if state[cell] == 0:
			largest = maxi(largest, _flood(state, side, cell))
	return largest * CELL * CELL


func _block(state: PackedByteArray, side: int, solid: ScenerySolid) -> void:
	var box: AABB = _box(solid).grow(HALF_WIDE)
	var back: Transform3D = solid.at.affine_inverse()
	var foot: Vector2i = _cell(side, box.position)
	var end: Vector2i = _cell(side, box.end)
	for z: int in range(foot.y, end.y + 1):
		for x: int in range(foot.x, end.x + 1):
			for high: float in [STEPPED_OVER, 1.0, HEAD]:
				var at: Vector3 = back * Vector3(
					(x + 0.5 - side * 0.5) * CELL, high, (z + 0.5 - side * 0.5) * CELL
				)
				if (at.abs() - solid.half).max(Vector3.ZERO).length() < HALF_WIDE:
					state[z * side + x] = 1
					break


func _cell(side: int, at: Vector3) -> Vector2i:
	var cell: Vector2i = Vector2i(
		floori(at.x / CELL + side * 0.5), floori(at.z / CELL + side * 0.5)
	)
	return cell.clampi(0, side - 1)


## Fills what can be reached from `from` and says how many cells that were.
func _flood(state: PackedByteArray, side: int, from: int) -> int:
	var count: int = 0
	var open: PackedInt32Array = [from]
	state[from] = 2
	while not open.is_empty():
		var cell: int = open[open.size() - 1]
		open.resize(open.size() - 1)
		count += 1
		for next: int in [
			cell - 1 if cell % side > 0 else -1, cell + 1 if cell % side < side - 1 else -1,
			cell - side, cell + side,
		]:
			if next >= 0 and next < state.size() and state[next] == 0:
				state[next] = 2
				open.append(next)
	return count


## A chunk that is no longer wanted drops what it was building.
func test_a_place_dropped_half_built_is_not_kept() -> void:
	var is_put_off: bool = false
	for kind: StringName in SceneryRecipes.HAMLET_KINDS:
		var place: KitPlace = SceneryRecipes.begin(kind, 1)
		var held: WeakRef = weakref(place)
		is_put_off = place.build_more() or is_put_off
		place = null
		assert_null(held.get_ref(), "%s is gone" % kind)
	assert_true(is_put_off, "some of them put things off")
