extends GutTest
## Every module of the kit: what is seen of it and what is solid of it are the
## same thing, it is as high as a thing may be, no larger than it says, cheap
## enough, and the same wherever it is asked for.

## In between these two heights over the ground nothing ends: a body would
## neither step over it nor be stopped by it, m.
const SOLID_FROM: float = 0.5
const FLAT_TO: float = 0.3
## How far what is drawn may stand out from what is solid, m.
const AGREEMENT: float = 0.101
## How far these stand out: small stuff that hangs from or sticks out of them,
## a cart's shafts and stakes, the arm of a scale, and coping that throws the
## rain off. Nobody could stand behind any of it.
const STICKS_OUT: Dictionary[StringName, float] = {
	&"wall_ragged": 0.15, &"wall_raked": 0.15, &"wall_stump": 0.18, &"pier": 0.17,
	&"gable": 0.33, &"gable_cut": 0.27, &"gable_low": 0.27, &"field_wall": 0.13,
	&"field_wall_low": 0.14, &"field_wall_end": 0.16, &"cairn_pile": 0.18, &"rafters": 0.37,
	&"slates": 0.37, &"gate": 0.19, &"sheet_hanging": 0.13, &"kiln": 0.14, &"three_legs": 0.26,
	&"derrick": 0.25, &"gantry": 0.18, &"winch": 0.23, &"weigh_post": 0.49, &"pump_wheel": 0.33,
	&"wheel": 0.13, &"cart_small": 0.18, &"cart_small_broken": 0.33, &"cart_big": 0.27,
	&"cart_loaded": 0.26,
	&"bench": 0.24, &"plough": 0.15, &"wall_coped": 0.12, &"wall_broken": 0.12,
	&"tank": 0.11, &"banker": 0.14,
	&"saw_frame": 0.42, &"lean_to": 0.16,
	# Loose slates, stones out of line, sills, and the caps of a granary's feet.
	&"slated_torn": 0.26, &"flagged_torn": 0.26, &"bay_low": 0.12, &"bay_torn_up": 0.12,
	&"hearth": 0.11, &"mill_tower": 0.16, &"granary_loft": 0.19,
	&"works_shed": 0.33, &"ropeway_tower": 0.44, &"ropeway_tray": 0.27, &"raking_shore": 0.12,
	&"tram_tipped": 0.13, &"mast_crane": 0.44,
	# The wheel of its winch, and the slings its load hangs in.
	&"hoist_post": 0.14,
	# The great wheel in its loft, which nobody can get up to.
	&"ropeway_house": 1.32,
}
## A loose slope or a rock: solid only within its round sides.
const SOFT_BY: float = 0.42
## The ropes over a slab in its sling hold nothing up that a round would meet.
const ROPED: Array[StringName] = [&"hung_slab"]
const LEAST_MODULES: int = 45
const MOST_TRIANGLES: int = 2700
const MOST_FAR_TRIANGLES: int = 60
## Shape and tint both come round again after this many.
const VARIETIES: int = 8
const BURN: float = 0.5
const NAV: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")


func test_the_kit_has_its_modules_and_no_two_of_one_name() -> void:
	var modules: Array[StringName] = SceneryKit.modules()
	assert_gte(modules.size(), LEAST_MODULES)
	for module: StringName in modules:
		assert_eq(modules.count(module), 1, module)
		assert_true(SceneryKit.has(module), module)
		assert_false(SceneryRecipes.kinds().has(module), "%s is no kind of place" % module)


func test_nothing_ends_at_a_height_between_a_step_and_a_wall() -> void:
	for module: StringName in SceneryKit.modules():
		if SceneryKit.is_raised(module) or _trims().has(module) or _walked_up().has(module):
			continue
		for variety: int in VARIETIES:
			var piece: SceneryPiece = _piece(module, variety)
			var solids: Array[ScenerySolid] = SceneryKit.solids(piece)
			for solid: ScenerySolid in solids:
				assert_gte(_box(solid).end.y, SOLID_FROM - 0.002, "%s %d" % [module, variety])
			if solids.is_empty() and not _not_solid().has(module):
				assert_lte(_drawn(piece).end.y, FLAT_TO + 0.002, "%s %d" % [module, variety])


## The one exception: a mound begins at the ground. It has to be a stair that
## an animal goes up from every side, none of its steps too high or too narrow.
func test_a_mound_is_walked_up_from_every_side() -> void:
	var climb: float = NAV.agent_max_climb
	for module: StringName in _walked_up():
		var steps: Array[ScenerySolid] = SceneryKit.solids(_piece(module, 0))
		var under: AABB = AABB()
		for step: ScenerySolid in steps:
			var box: AABB = _box(step)
			assert_between(box.end.y - under.end.y, 0.05, climb + 0.001, module)
			if step != steps[0]:
				for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
					var tread: float = under.end[axis] - box.end[axis]
					var rise: float = box.end.y - under.end.y
					assert_lt(rise / tread, tan(deg_to_rad(NAV.agent_max_slope)), module)
			under = box
		assert_gte(under.end.y, SOLID_FROM, "it is a mound at all")


func test_what_is_drawn_of_a_module_is_solid_and_what_is_solid_is_drawn() -> void:
	for module: StringName in SceneryKit.modules():
		if _trims().has(module) or _not_solid().has(module) or ROPED.has(module):
			continue
		var most: float = STICKS_OUT.get(module, AGREEMENT)
		if _soft().has(module):
			most = SOFT_BY
		var off: float = 0.0
		var over: float = 0.0
		for variety: int in VARIETIES:
			var piece: SceneryPiece = _piece(module, variety)
			if SceneryKit.solids(piece).is_empty():
				continue
			if not _branched().has(module):
				off = maxf(off, _stands_out(piece))
			over = maxf(over, _solid_unseen(piece))
		assert_lte(off, most, "%s is seen where it is not solid" % module)
		assert_lte(over, AGREEMENT, "%s is solid where nothing is seen" % module)


func test_a_module_reaches_no_further_than_it_says_and_costs_little() -> void:
	for module: StringName in SceneryKit.modules():
		for variety: int in VARIETIES:
			var piece: SceneryPiece = _piece(module, variety)
			var radius: float = SceneryKit.radius(piece)
			var triangles: int = 0
			var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
			assert_gt(arrays.size(), 0, module)
			var out: float = 0.0
			for id: StringName in arrays:
				assert_has(SceneryMaterials.ids(), id)
				triangles += arrays[id][Mesh.ARRAY_INDEX].size() / 3
				for corner: Vector3 in arrays[id][Mesh.ARRAY_VERTEX]:
					out = maxf(out, Vector2(corner.x, corner.z).length())
			assert_lte(out, radius + 0.1, "%s %d" % [module, variety])
			for solid: ScenerySolid in SceneryKit.solids(piece):
				assert_lte(_reach(solid), radius + 0.1, "%s %d" % [module, variety])
			assert_lte(triangles, MOST_TRIANGLES, module)
			var far: Array = SceneryKit.far_arrays(piece)
			if not far.is_empty():
				assert_lte(far[Mesh.ARRAY_INDEX].size() / 3, MOST_FAR_TRIANGLES, module)


func test_every_surface_says_of_every_corner_what_the_shader_asks() -> void:
	for module: StringName in SceneryKit.modules():
		var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(_piece(module, 1))
		for id: StringName in arrays:
			var count: int = arrays[id][Mesh.ARRAY_VERTEX].size()
			assert_eq(arrays[id][Mesh.ARRAY_NORMAL].size(), count, module)
			assert_eq(arrays[id][Mesh.ARRAY_TANGENT].size(), count * 4, module)
			assert_eq(arrays[id][Mesh.ARRAY_COLOR].size(), count, module)
			assert_eq(arrays[id][Mesh.ARRAY_TEX_UV].size(), count, module)
			assert_eq(arrays[id][Mesh.ARRAY_TEX_UV2].size(), count, module)
			var is_sound: bool = true
			for normal: Vector3 in arrays[id][Mesh.ARRAY_NORMAL]:
				is_sound = is_sound and absf(normal.length() - 1.0) < 0.01
			assert_true(is_sound, "every normal of %s is one long" % module)


func test_a_module_may_be_drawn_a_part_at_a_time() -> void:
	SceneryKit.forget()
	var piece: SceneryPiece = _piece(&"kiln", 3)
	var whole: Dictionary[StringName, Array] = SceneryKit._build(piece, true).arrays()
	var parts: int = 1
	while not SceneryKit.draw_part(piece):
		assert_false(SceneryKit.is_drawn(piece))
		parts += 1
	assert_eq(parts, KitKiln.DRUMS.size())
	assert_eq(SceneryKit.arrays(piece), whole)


## From far off a piece is drawn with one material, and has to look like the
## full one all the same: here the means of both are set side by side.
func test_a_piece_keeps_its_colour_from_far_off() -> void:
	var wall: SceneryPiece = _piece(&"wall", 0)
	var sawn: SceneryPiece = _piece(&"block_sawn", 0)
	var stone: Color = SceneryKit.far_tint(wall, KitWork.STONE)
	assert_almost_eq(stone.r * FarLook.RANGE, 0.84, 0.06, "the photographed wall, a little worn")
	assert_gt(SceneryKit.far_tint(sawn, KitWork.STONE).r, stone.r * 1.15, "sawn stone is a little paler")
	var orange: Color = SceneryKit.far_tint(_piece(&"canopy", 0), KitWork.WOOD)
	assert_gt(orange.r, orange.b * 3.0, "cloth, whatever it is as hard as")
	for module: StringName in SceneryKit.modules():
		var piece: SceneryPiece = _piece(module, 0)
		for plain: ScenerySolid in SceneryKit.plains(piece):
			var tint: Color = SceneryKit.far_tint(piece, plain.surface)
			assert_between(minf(minf(tint.r, tint.g), tint.b), 0.01, 1.0, module)
			assert_lte(maxf(maxf(tint.r, tint.g), tint.b), 1.0, "%s: a corner holds no more" % module)
	var burnt: SceneryPiece = SceneryPiece.make(&"post", Transform3D.IDENTITY, Vector3.ONE, 0, 1.0)
	var whole: Color = SceneryKit.far_tint(_piece(&"post", 0), KitWork.WOOD)
	assert_lt(SceneryKit.far_tint(burnt, KitWork.WOOD).r, whole.r * 0.5, "coal")
	assert_true(FarLook.is_masonry(&"wall", KitWork.STONE))
	assert_false(FarLook.is_masonry(&"rock", KitWork.STONE))
	for id: StringName in [SceneryMaterials.MASONRY, SceneryMaterials.FAR]:
		var shader: String = SceneryMaterials.of(id).shader.code
		for burn: Array in [
			["scorch_color", FarMeasure.SCORCH], ["char_color", FarMeasure.CHAR],
			["ash_color", Vector3(0.088, 0.081, 0.073)],
		]:
			var told: String = shader.get_slice("%s = vec3(" % burn[0], 1).get_slice(")", 0)
			var says: PackedFloat64Array = told.split_floats(", ")
			assert_almost_eq(Vector3(says[0], says[1], says[2]), burn[1], Vector3.ONE * 0.0001)
	var far: ShaderMaterial = FarLook.material()
	var near: ShaderMaterial = SceneryMaterials.of(SceneryMaterials.MASONRY)
	var gain: Vector3 = far.get_shader_parameter(&"albedo_gain")
	var own: Vector3 = near.get_shader_parameter(&"albedo_gain")
	assert_almost_eq(gain, own * FarLook.RANGE, Vector3.ONE * 0.001, "twice the wall's own")
	for same: StringName in [
		&"surface_albedo", &"surface_normal", &"photo_mean", &"tile_m", &"saturation",
		&"photo_contrast",
	]:
		assert_eq(far.get_shader_parameter(same), near.get_shader_parameter(same), same)
	var cut: ShaderMaterial = SceneryMaterials.of(SceneryMaterials.ASHLAR)
	assert_eq(far.get_shader_parameter(&"streak_photo"), cut.get_shader_parameter(&"surface_albedo"))
	assert_eq(far.get_shader_parameter(&"streak_mean"), cut.get_shader_parameter(&"photo_mean"))


## Hardly any ash stays on a steep roof, near by or from far off.
func test_what_faces_up_holds_as_much_ash_from_far_off() -> void:
	assert_almost_eq(
		FarLook.ash_share(&"slated", KitWork.STONE), KitHamletRoofs.DUST, 0.02, "a roof"
	)
	assert_almost_eq(FarLook.ash_share(&"wall", KitWork.STONE), 1.0, 0.1, "the top of a wall")


## A stack of great stones without a joint in it looks like a block of flats.
func test_cut_stone_keeps_its_courses_from_far_off() -> void:
	var courses: Dictionary[StringName, float] = {
		&"stone_tower": FarLook.COURSES[SceneryMaterials.ASHLAR],
		&"pier": FarLook.COURSES[SceneryMaterials.DRESSED],
		&"wall": 0.0, &"rock": 0.0, &"slated": 0.0, &"post": 0.0, &"mason_tent": 0.0,
	}
	for module: StringName in courses:
		var far: Array = SceneryKit.far_arrays(_piece(module, 1))
		for seen: Vector2 in far[Mesh.ARRAY_TEX_UV2]:
			assert_almost_eq(seen.y, courses[module], 0.001, module)
	var tower: Array = SceneryKit.far_arrays(_piece(&"stone_tower", 1))
	var points: PackedVector3Array = tower[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = tower[Mesh.ARRAY_TEX_UV]
	assert_almost_eq(
		uvs[4].distance_to(uvs[7]), points[4].distance_to(points[7]), 0.001,
		"in metres down its sides, so that a course is as high on every box"
	)
	assert_eq(FarLook.course_of(&"stone_tower", ScenerySolid.make(
		Transform3D.IDENTITY, Vector3.ONE * 0.5, KitWork.STONE
	)), 0.0, "one stone is not laid in courses")


func test_a_heap_is_round_from_far_off_and_faces_outward() -> void:
	for module: StringName in [&"rock", &"mound", &"clamp"]:
		var far: Array = SceneryKit.far_arrays(_piece(module, 1))
		var points: PackedVector3Array = far[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = far[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = far[Mesh.ARRAY_INDEX]
		var middle: Vector3 = SceneryKit.plains(_piece(module, 1))[0].at.origin
		var widest: float = 0.0
		var above: float = 0.0
		for point: Vector3 in points:
			widest = maxf(widest, absf(point.x))
			if point.y > middle.y + 0.2:
				above = maxf(above, absf(point.x))
		assert_lt(above, widest * 0.95, module)
		var is_outward: bool = true
		for first: int in range(0, indices.size(), 3):
			var a: Vector3 = points[indices[first]]
			var b: Vector3 = points[indices[first + 1]]
			var c: Vector3 = points[indices[first + 2]]
			var faces: Vector3 = (c - a).cross(b - a)
			is_outward = is_outward and faces.dot(normals[indices[first]]) > 0.0
			is_outward = is_outward and faces.dot((a + b + c) / 3.0 - middle) > 0.0
		assert_true(is_outward, module)


func test_the_same_piece_is_the_same_whether_or_not_it_was_drawn_before() -> void:
	for module: StringName in SceneryKit.modules():
		var piece: SceneryPiece = _piece(module, 5)
		var work: KitWork = SceneryKit._build(piece, false)
		var again: KitWork = SceneryKit._build(piece, true)
		var more: KitWork = SceneryKit._build(piece, true)
		assert_eq(work.solids.size(), again.solids.size(), module)
		for index: int in work.solids.size():
			assert_eq(work.solids[index].at, again.solids[index].at, module)
			assert_eq(work.solids[index].half, again.solids[index].half, module)
		assert_eq(again.arrays(), more.arrays(), module)


func test_a_wall_is_made_to_measure() -> void:
	for size: Vector3 in [Vector3(1.0, 0.9, 0.5), Vector3(5.5, 3.8, 0.7)]:
		var piece: SceneryPiece = SceneryPiece.make(&"wall", Transform3D.IDENTITY, size)
		var box: AABB = _box(SceneryKit.solids(piece)[0])
		assert_almost_eq(box.size.x, size.x, 0.02)
		assert_almost_eq(box.end.y, size.y, 0.02)
		assert_almost_eq(box.size.z, size.z, 0.02)
		assert_lt(box.position.y, -1.0, "it goes on under the ground")


func test_every_solid_says_what_it_is_of_and_nothing_is_tin() -> void:
	for module: StringName in SceneryKit.modules():
		for solid: ScenerySolid in SceneryKit.solids(_piece(module, 2)):
			assert_not_null(solid.surface, module)
			assert_ne(solid.surface.id, &"tin", module)
			assert_almost_eq(solid.at.basis.determinant(), 1.0, 0.001, module)


func _piece(module: StringName, variety: int) -> SceneryPiece:
	return SceneryPiece.make(module, Transform3D.IDENTITY, Vector3.ONE, variety, BURN)


func _trims() -> Array[StringName]:
	return KitDressings.TRIM


func _walked_up() -> Array[StringName]:
	return KitGround.WALKED_UP


func _soft() -> Array[StringName]:
	return (
		KitGround.SOFT + KitRelics.SOFT + KitRubble.SOFT + KitPeat.SOFT + KitFieldsThings.SOFT
		+ KitLinesFallen.SOFT
	)


func _branched() -> Array[StringName]:
	return KitSnags.BRANCHED + KitDeadWood.BRANCHED + KitFieldsGrowth.BRANCHED


func _not_solid() -> Array[StringName]:
	return KitRelics.NOT_SOLID + KitWorksShores.NOT_SOLID


func _box(solid: ScenerySolid) -> AABB:
	return solid.at * AABB(-solid.half, solid.half * 2.0)


func _reach(solid: ScenerySolid) -> float:
	var out: float = 0.0
	for corner: int in 8:
		var way: Vector3 = Vector3(corner & 1, corner >> 1 & 1, corner >> 2 & 1) * 2.0 - Vector3.ONE
		var at: Vector3 = solid.at * (solid.half * way)
		out = maxf(out, Vector2(at.x, at.z).length())
	return out


## Round all that is seen of a piece.
func _drawn(piece: SceneryPiece) -> AABB:
	var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
	var box: AABB = AABB()
	for id: StringName in arrays:
		for corner: Vector3 in arrays[id][Mesh.ARRAY_VERTEX]:
			box = AABB(corner, Vector3.ZERO) if box == AABB() else box.expand(corner)
	return box


## How far the furthest corner that is seen is from anything solid, m. What
## is low enough to step over does not count.
func _stands_out(piece: SceneryPiece) -> float:
	var solids: Array[ScenerySolid] = SceneryKit.solids(piece)
	var frames: Array[Transform3D] = []
	for solid: ScenerySolid in solids:
		frames.append(solid.at.affine_inverse())
	var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(piece)
	var worst: float = 0.0
	for id: StringName in arrays:
		for corner: Vector3 in arrays[id][Mesh.ARRAY_VERTEX]:
			if corner.y < SOLID_FROM and not SceneryKit.is_raised(piece.module):
				continue
			var near: float = INF
			for index: int in solids.size():
				var out: Vector3 = (frames[index] * corner).abs() - solids[index].half
				near = minf(near, out.max(Vector3.ZERO).length())
			worst = maxf(worst, near)
	return worst


## How far what is solid reaches past all that is seen, to any side or up, m.
func _solid_unseen(piece: SceneryPiece) -> float:
	var seen: AABB = _drawn(piece)
	var over: float = 0.0
	for solid: ScenerySolid in SceneryKit.solids(piece):
		var box: AABB = _box(solid)
		var past: Vector3 = (box.end - seen.end).max(seen.position - box.position)
		over = maxf(over, maxf(maxf(past.x, past.z), box.end.y - seen.end.y))
	return over


func test_everything_faces_outward() -> void:
	for module: StringName in SceneryKit.modules():
		var arrays: Dictionary[StringName, Array] = SceneryKit.arrays(
			SceneryPiece.make(module, Transform3D.IDENTITY)
		)
		for id: StringName in arrays:
			# Cut-out cards are drawn from both sides: they have no inside.
			if id == SceneryMaterials.PLANTS:
				continue
			var points: PackedVector3Array = arrays[id][Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[id][Mesh.ARRAY_INDEX]
			var volume: float = 0.0
			for first: int in range(0, order.size(), 3):
				var a: Vector3 = points[order[first]]
				volume += a.dot((points[order[first + 2]] - a).cross(points[order[first + 1]] - a))
			assert_gt(volume, -0.0001, "%s in %s is not inside out" % [module, id])
