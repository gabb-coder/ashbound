extends GutTest
## Every kind of place keeps its height and its outline when it is no more than a
## few shapes (FarOutline), told from what its plain mesh and those cover from the
## side.

const SETTINGS: SceneryViewSettings = preload(
	"res://src/world/scenery/view/default_scenery_view.tres"
)
const SEEDS: int = 6
const LEAST_HIGH: float = 0.95
const LEAST_COVERED: float = 0.8
## It may cover so much, as a share of the same, where nothing was.
const MOST_ADDED: float = 0.45
## A dot of the screen at the 400 m from which it is seen so, m, and halved so
## many times to see how much of one is covered.
const DOT: float = 0.6
const HALVED: int = 3
const WAYS: int = 4


func test_every_place_keeps_its_height_and_its_outline() -> void:
	for kind: StringName in SceneryRecipes.kinds():
		if SceneryRecipes.SMALL_KINDS.has(kind):
			continue
		var worst: Vector3 = Vector3(1.0, 1.0, 0.0)
		var most: int = roundi(SETTINGS.coarse_triangles * SceneryRecipes.far_share(kind))
		var counted: int = 0
		for from_seed: int in range(1, SEEDS + 1):
			var join: FarJoin = _joined(kind, from_seed)
			var whole: Array = join.surface(Basis.IDENTITY)
			var coarse: Array = join.coarse_surface(whole)
			if coarse == whole:
				assert_lte(_count(whole), most, kind)
				continue
			counted = maxi(counted, _count(coarse))
			assert_lt(_count(coarse), _count(whole), kind)
			var told: Vector3 = _held_against(whole, coarse)
			worst = Vector3(minf(worst.x, told.x), minf(worst.y, told.y), maxf(worst.z, told.z))
		if counted == 0:
			continue
		gut.p("%s: %.2f as high, %.2f covered, %.2f added, at most %d triangles" % [
			kind, worst.x, worst.y, worst.z, counted,
		])
		assert_lte(float(counted), most * FarOutline.SETTINGS.most_times, kind)
		assert_gt(worst.x, LEAST_HIGH, "%s: its height" % kind)
		assert_gt(worst.y, LEAST_COVERED, "%s: its outline" % kind)
		assert_lt(worst.z, MOST_ADDED, "%s: and no more" % kind)


func test_all_of_it_looks_outwards() -> void:
	for kind: StringName in [&"tor", &"orchard", &"hay_barn"] as Array[StringName]:
		var coarse: Array = _joined(kind, 1).coarse_surface([])
		var points: PackedVector3Array = coarse[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = coarse[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = coarse[Mesh.ARRAY_INDEX]
		for first: int in range(0, indices.size(), 3):
			var a: Vector3 = points[indices[first]]
			var faces: Vector3 = (points[indices[first + 2]] - a).cross(
				points[indices[first + 1]] - a
			)
			if faces.length() > 0.001 and faces.normalized().dot(normals[indices[first]]) < 0.7:
				fail_test("%s: a face is lit from behind" % kind)
				return
	pass_test("all of them")


func test_a_shape_is_closed_to_whoever_stands_outside() -> void:
	var rock: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis(Vector3.UP, 0.3), Vector3(1.0, 2.0, 3.0)), Vector3(1.0, 0.7, 1.2),
		KitWork.STONE
	)
	rock.narrows = 0.3
	var bar: ScenerySolid = ScenerySolid.make(
		Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3.ONE), Vector3(0.1, 2.0, 0.1), KitWork.WOOD
	)
	var outline: PackedVector2Array = [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(0.0, 1.0)]
	var of_bar: FarBar = FarBar.of(bar, FarOutline.SETTINGS)
	of_bar.draw(KitMesh.new(0))
	for form: FarForm in [FarForm.rock(rock), FarForm.slab(rock, outline), of_bar]:
		var mesh: KitMesh = KitMesh.new(0)
		form.draw(mesh)
		assert_eq(mesh.triangle_count(), form.triangles())
		var made: Array = mesh.arrays()
		var points: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
		var middle: Vector3 = Vector3.ZERO
		for point: Vector3 in points:
			middle += point / points.size()
		for index: int in points.size():
			assert_gt((points[index] - middle).dot(made[Mesh.ARRAY_NORMAL][index]), 0.0)


func _joined(kind: StringName, from_seed: int) -> FarJoin:
	var share: float = SceneryRecipes.far_share(kind)
	var join: FarJoin = FarJoin.new(
		SceneryRecipes.make(kind, from_seed, from_seed % 2 == 0),
		roundi(SETTINGS.far_triangles * share), roundi(SETTINGS.coarse_triangles * share)
	)
	while not join.step():
		pass
	return join


static func _count(surface: Array) -> int:
	return surface[Mesh.ARRAY_INDEX].size() / 3


## How high `coarse` is, how much it covers of what `whole` does and how much
## besides, as shares.
func _held_against(whole: Array, coarse: Array) -> Vector3:
	var box: AABB = FarJoin.mesh_of(whole).get_aabb()
	var told: Vector3 = Vector3(FarJoin.mesh_of(coarse).get_aabb().end.y / box.end.y, 1.0, 0.0)
	var radius: float = Vector2(
		maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))
	).length() + DOT
	for way: int in WAYS:
		var turn: Basis = Basis(Vector3.UP, way * PI / WAYS)
		var was: PackedFloat32Array = _covered(whole, turn, radius, box.end.y + DOT)
		var now: PackedFloat32Array = _covered(coarse, turn, radius, box.end.y + DOT)
		var all: float = 0.0
		var kept: float = 0.0
		var added: float = 0.0
		for dot: int in was.size():
			all += was[dot]
			kept += minf(was[dot], now[dot])
			added += maxf(now[dot] - was[dot], 0.0)
		told.y = minf(told.y, kept / all)
		told.z = maxf(told.z, added / all)
	return told


## How much of each dot `surface` covers, seen level from one side: all that is
## over the ground.
func _covered(surface: Array, turn: Basis, radius: float, high: float) -> PackedFloat32Array:
	var fine: int = 1 << HALVED
	var step: float = DOT / fine
	var size: Vector2i = Vector2i(ceili(radius * 2.0 / DOT), ceili(high / DOT)) * fine
	var picture: Image = Image.create(size.x, size.y, false, Image.FORMAT_RF)
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var flat: PackedVector2Array = []
	for point: Vector3 in points:
		var there: Vector3 = turn * point
		flat.append(Vector2(there.x + radius, there.y) / step)
	var indices: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
	for first: int in range(0, indices.size(), 3):
		_fill(picture, flat[indices[first]], flat[indices[first + 1]], flat[indices[first + 2]])
	for halved: int in HALVED:
		picture.shrink_x2()
	return picture.get_data().to_float32_array()


func _fill(picture: Image, a: Vector2, b: Vector2, c: Vector2) -> void:
	var corners: PackedVector2Array = [a, b, c]
	var low: int = maxi(ceili(minf(a.y, minf(b.y, c.y)) - 0.5), 0)
	var high: int = mini(ceili(maxf(a.y, maxf(b.y, c.y)) - 0.5), picture.get_height())
	for row: int in range(low, high):
		var from: float = INF
		var to: float = -INF
		for index: int in 3:
			var one: Vector2 = corners[index]
			var next: Vector2 = corners[(index + 1) % 3]
			if (one.y <= row + 0.5) != (next.y <= row + 0.5):
				var x: float = lerpf(one.x, next.x, (row + 0.5 - one.y) / (next.y - one.y))
				from = minf(from, x)
				to = maxf(to, x)
		var first: int = ceili(from - 0.5)
		picture.fill_rect(Rect2i(first, row, ceili(to - 0.5) - first, 1), Color.WHITE)
