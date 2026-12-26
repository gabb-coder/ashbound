extends GutTest
## The figures of the scatter as tools/models/build_scatter.py made them: they
## are all there, as fine as they may be, alike near and far, and solid where
## they are drawn.

## The most triangles each layer may have near, in the middle and afar, and
## in what casts its shadow.
const MOST: Dictionary[StringName, Vector4i] = {
	&"trees": Vector4i(1500, 300, 45, 72), &"boulders": Vector4i(350, 0, 50, 50),
	&"stumps": Vector4i(340, 0, 0, 72), &"walls": Vector4i(150, 0, 12, 12),
	&"stones": Vector4i(120, 0, 34, 0), &"litter": Vector4i(220, 0, 0, 0),
	&"bushes": Vector4i(450, 0, 80, 30), &"cover": Vector4i(90, 0, 24, 0),
}
## And where a limb is less than a dot of the screen, for what has such a level.
const MOST_AFAR: Dictionary[StringName, int] = {&"trees": 27, &"bushes": 36}
## The same for those that are of more, or stand by the hundred: plants of many
## stalks, stones of which many are one figure, a whole clump of trees.
const MOST_OF: Dictionary[StringName, Vector4i] = {
	&"tree_thicket": Vector4i(620, 170, 40, 80), &"boulder_outcrop": Vector4i(530, 0, 75, 75),
	&"log_rooted": Vector4i(600, 0, 0, 72), &"stone_scree": Vector4i(290, 0, 70, 0),
	&"stone_family": Vector4i(190, 0, 45, 0), &"pebble_drift": Vector4i(310, 0, 0, 0),
	&"slate_shards": Vector4i(270, 0, 0, 0),
}
## And the fewest any has: what is painted on cards needs hardly any.
const FEWEST: int = 10
## Drawn by itself, and yet as high as a hip: whoever crouches behind it is seen
## through it, m (contract).
const SOFT: float = 0.9
## Any other thing that is not solid is lower than this, m.
const FLAT: float = 0.3
## All of them may weigh this much together, bytes.
const MOST_WEIGHT: int = 1_000_000
const FOLDER: String = "res://assets/models/scenery/"
## What is drawn and what is solid agree to this, m.
const AGREE: float = 0.10
## A figure afar is as high as near, but lacks the ends of the twigs and the
## stones at its foot, thinner there than a dot of the screen: how much lower or
## narrower it may be, as a share of the largest side of the near one.
const LOWER: float = 0.07
const NARROWER: float = 0.2
## What casts the shadow may stand out of what is drawn by this, m.
const PROXY_OUT: float = 0.03
## Which ways a point looks to find out whether it is inside.
const WAYS: Array[Vector3] = [Vector3.UP, Vector3(0.02, 0.6, 0.8), Vector3(0.8, 0.6, -0.03)]
## Points tried along each side of a solid.
const ALONG: int = 4


func test_every_figure_has_its_meshes_and_none_is_too_fine() -> void:
	for figure: StringName in ScatterKit.figures():
		var layer: StringName = ScatterKit.layer_of(figure)
		var look: ScatterLook = ScatterKit.look(figure, false)
		var most: Vector4i = MOST_OF.get(figure, MOST[layer])
		assert_between(_triangles(look.near), FEWEST, most.x, "%s near" % figure)
		assert_lte(_triangles(look.mid), most.y, "%s in the middle" % figure)
		assert_lte(_triangles(look.far), most.z, "%s afar" % figure)
		assert_lte(_triangles(look.afar), MOST_AFAR.get(layer, 0), "%s on the skyline" % figure)
		assert_lte(_triangles(look.proxy), most.w, "%s, its shadow" % figure)
		assert_eq(look.mid != null, layer == ScatterKit.TREES, figure)
		if look.draw_to > look.far_from:
			assert_not_null(look.far, "%s is drawn past %.0f m" % [figure, look.far_from])
		if look.shadow_to > 0.0 and figure != &"wall_rubble":
			assert_not_null(look.proxy, "%s casts a shadow" % figure)
		assert_eq(
			look.near.surface_get_material(0), SceneryMaterials.of(look.material), figure)


func test_what_is_not_solid_hides_nobody() -> void:
	var rules: SceneryRules = load("res://src/world/scenery/default_scenery_rules.tres")
	for rule: SceneryScatterRule in rules.scatter:
		for figure: StringName in rule.figures:
			if not ScatterBoxes.SOLID.has(figure):
				var top: float = ScatterKit.BODY[figure].y * ScatterKit.scale_of(figure, rule.largest)
				assert_lte(top, SOFT if ScatterKit.PLANTS.has(figure) else FLAT, figure)


func test_all_meshes_together_are_small() -> void:
	var weight: int = 0
	for file: String in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".res"):
			weight += FileAccess.get_file_as_bytes(FOLDER + file).size()
	assert_between(weight, 1, MOST_WEIGHT)


func test_a_figure_is_as_large_afar_as_near() -> void:
	for figure: StringName in ScatterKit.figures():
		var look: ScatterLook = ScatterKit.look(figure, false)
		var near: AABB = _shown(look.near)
		assert_almost_eq(near.end.y, ScatterKit.BODY[figure].y, 0.01, "%s is as high as told" % figure)
		for other: ArrayMesh in [look.mid, look.far, look.afar] as Array[ArrayMesh]:
			if other == null:
				continue
			var there: AABB = _shown(other)
			for axis: int in 3:
				var off: float = near.size[near.size.max_axis_index()]
				off *= LOWER if axis == Vector3.AXIS_Y else NARROWER
				assert_almost_eq(there.position[axis], near.position[axis], off, "%s, side %d" % [figure, axis])
				assert_almost_eq(there.end[axis], near.end[axis], off, "%s, side %d" % [figure, axis])


func test_what_casts_the_shadow_hides_inside_the_figure() -> void:
	for figure: StringName in ScatterKit.figures():
		var look: ScatterLook = ScatterKit.look(figure, false)
		if look.proxy != null:
			assert_true(_shown(look.near).grow(PROXY_OUT).encloses(_shown(look.proxy)), figure)


func test_solids_lie_inside_what_is_drawn() -> void:
	for figure: StringName in ScatterBoxes.SOLID:
		var solids: Array[ScenerySolid] = ScatterKit.solids(figure, ScatterKit.SIZES)
		var scale: float = ScatterKit.scale_of(figure, ScatterKit.SIZES)
		var faces: PackedVector3Array = ScatterKit.look(figure, false).near.get_faces()
		var worst: float = 0.0
		for solid: ScenerySolid in solids:
			for at: Vector3 in _skin_of(solid):
				if at.y > 0.0:
					worst = maxf(worst, _outside(faces, at / scale) * scale)
		assert_lte(worst, AGREE, "%s is solid %.2f m outside itself" % [figure, worst])


func test_solids_are_straight_boxes_that_grow_with_the_figure() -> void:
	for figure: StringName in ScatterKit.figures():
		var small: Array[ScenerySolid] = ScatterKit.solids(figure, 1)
		var large: Array[ScenerySolid] = ScatterKit.solids(figure, ScatterKit.SIZES)
		assert_eq(small.size(), large.size(), figure)
		assert_eq(small.is_empty(), not ScatterBoxes.SOLID.has(figure), figure)
		var by: float = (
			ScatterKit.scale_of(figure, ScatterKit.SIZES) / ScatterKit.scale_of(figure, 1))
		for index: int in small.size():
			assert_almost_eq(small[index].at.basis.determinant(), 1.0, 0.0001, figure)
			assert_almost_eq(large[index].half, small[index].half * by, Vector3.ONE * 0.001, figure)
			assert_almost_eq(
				large[index].at.origin, small[index].at.origin * by, Vector3.ONE * 0.001, figure)
	for figure: StringName in ScatterBoxes.SOLID:
		assert_has(ScatterKit.figures(), figure)


func test_lengths_of_wall_meet_end_to_end() -> void:
	for figure: StringName in [&"wall_whole", &"wall_low"] as Array[StringName]:
		var solid: ScenerySolid = ScatterKit.solids(figure, 1)[0]
		assert_almost_eq(solid.half.x, 1.0, 0.001, figure)
		assert_almost_eq(solid.at.origin.x, 0.0, 0.001, figure)


func _triangles(mesh: ArrayMesh) -> int:
	return 0 if mesh == null else mesh.get_faces().size() / 3


## The box round what of it is over the ground.
func _shown(mesh: ArrayMesh) -> AABB:
	var found: AABB = AABB()
	var is_first: bool = true
	for at: Vector3 in mesh.get_faces():
		var there: Vector3 = Vector3(at.x, maxf(at.y, 0.0), at.z)
		found = AABB(there, Vector3.ZERO) if is_first else found.expand(there)
		is_first = false
	return found


## Points all over the six sides of `solid`.
func _skin_of(solid: ScenerySolid) -> PackedVector3Array:
	var found: PackedVector3Array = []
	for axis: int in 3:
		for side: float in [-1.0, 1.0] as Array[float]:
			for step: int in ALONG * ALONG:
				var at: Vector3 = Vector3.ZERO
				at[axis] = side
				at[(axis + 1) % 3] = 2.0 * (step % ALONG) / (ALONG - 1) - 1.0
				at[(axis + 2) % 3] = 2.0 * (step / ALONG) / (ALONG - 1) - 1.0
				found.append(solid.at * (at * solid.half))
	return found


## How far `at` lies outside a mesh, m; 0 if it is inside. A figure may be of
## several bodies that run into each other: inside of one is where a ray leaves
## more of them than it enters.
func _outside(faces: PackedVector3Array, at: Vector3) -> float:
	for way: Vector3 in WAYS:
		var left: int = 0
		for first: int in range(0, faces.size(), 3):
			var a: Vector3 = faces[first]
			var b: Vector3 = faces[first + 1]
			var c: Vector3 = faces[first + 2]
			if Geometry3D.ray_intersects_triangle(at, way, a, b, c) != null:
				left += 1 if (c - a).cross(b - a).dot(way) > 0.0 else -1
		if left > 0:
			return 0.0
	var least: float = INF
	for first: int in range(0, faces.size(), 3):
		least = minf(least, at.distance_to(
			_nearest(at, faces[first], faces[first + 1], faces[first + 2])))
	return least


func _nearest(at: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var facing: Vector3 = (b - a).cross(c - a)
	if facing.length_squared() > 0.0:
		var flat: Vector3 = at - facing * (at - a).dot(facing) / facing.length_squared()
		var turns: Array[float] = [
			(b - a).cross(flat - a).dot(facing), (c - b).cross(flat - b).dot(facing),
			(a - c).cross(flat - c).dot(facing),
		]
		if turns.min() >= 0.0:
			return flat
	var best: Vector3 = a
	for pair: PackedVector3Array in [
		PackedVector3Array([a, b]), PackedVector3Array([b, c]), PackedVector3Array([c, a])
	] as Array[PackedVector3Array]:
		var there: Vector3 = Geometry3D.get_closest_point_to_segment(at, pair[0], pair[1])
		if there.distance_squared_to(at) < best.distance_squared_to(at):
			best = there
	return best
