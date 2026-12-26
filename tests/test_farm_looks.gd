extends GutTest
## Cold Acre as it is drawn: over its solids, within its ground, within what
## it may cost, and with nothing in it that the chapter needs missing.

const FARM: PackedScene = preload("res://src/world/story/cold_acre.tscn")
const SOLIDS: PackedScene = preload("res://src/world/story/cold_acre_solids.tscn")
const COAT: PackedScene = preload("res://src/story/props/torn_coat.tscn")
const BOX: PackedScene = preload("res://src/story/props/supply_box.tscn")
const FAR_TRIANGLES: int = 400
const NEAR_TRIANGLES: int = 50000
## What of the near farm may still be drawn further than SMALL_TO from it.
const FAR_OFF_TRIANGLES: int = 27000
const SMALL_TO: float = 45.0
const NEAR_DRAWS: int = 24
const MOST_PIECES: int = 900
## Nothing of the farm lies further from its middle than this, m.
const REACH: float = 40.0

var _farm: Node3D


func before_all() -> void:
	_farm = FARM.instantiate()
	add_child(_farm)


func after_all() -> void:
	_farm.free()


func _drawn(under: Node) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	for figure: Node in under.find_children("*", "GeometryInstance3D", true, false):
		if figure is MeshInstance3D or figure is MultiMeshInstance3D:
			found.append(figure)
	return found


func _triangles(figure: GeometryInstance3D) -> int:
	var mesh: Mesh = (
		(figure as MeshInstance3D).mesh if figure is MeshInstance3D
		else (figure as MultiMeshInstance3D).multimesh.mesh
	)
	var times: int = 1 if figure is MeshInstance3D else (figure as MultiMeshInstance3D).multimesh.instance_count
	return mesh.get_faces().size() / 3 * times


func test_nothing_drawn_lies_beyond_the_farms_ground() -> void:
	for figure: GeometryInstance3D in _drawn(_farm):
		if figure is MultiMeshInstance3D:
			continue
		var place: Transform3D = _farm.global_transform.affine_inverse() * figure.global_transform
		var furthest: float = 0.0
		for point: Vector3 in (figure as MeshInstance3D).mesh.get_faces():
			var at: Vector3 = place * point
			furthest = maxf(furthest, Vector2(at.x, at.z).length())
		assert_lt(furthest, REACH, str(figure.get_path()))


func test_near_and_far_change_over_and_cost_what_they_may() -> void:
	var far: FarmFar = _farm.get_node(^"Far")
	assert_lt(far.triangle_count(), FAR_TRIANGLES)
	var triangles: int = 0
	var draws: int = 0
	for figure: GeometryInstance3D in _drawn(_farm):
		if figure is JoinedShadow:
			assert_eq(figure.visibility_range_end, far.from_m, "as far as what it is the shadow of")
			continue
		if far.is_ancestor_of(figure):
			assert_almost_eq(figure.visibility_range_begin, far.from_m - far.early_m, 0.01)
			continue
		assert_between(figure.visibility_range_end, 1.0, far.from_m, "%s ends" % figure.name)
		triangles += _triangles(figure)
		draws += 1
	gut.p("Cold Acre near: %d triangles, %d draws; far: %d" % [triangles, draws, far.triangle_count()])
	assert_lt(triangles, NEAR_TRIANGLES)
	assert_lte(draws, NEAR_DRAWS)
	var pieces: MultiMeshInstance3D = _farm.get_node(^"Yard/Pieces")
	assert_between(pieces.multimesh.instance_count, 1, MOST_PIECES)


func test_from_the_yards_far_end_only_what_can_be_seen_is_drawn() -> void:
	var far: FarmFar = _farm.get_node(^"Far")
	var triangles: int = 0
	for figure: GeometryInstance3D in _drawn(_farm):
		if far.is_ancestor_of(figure):
			continue
		# Past its end by its margin it may still be there.
		if figure.visibility_range_end + figure.visibility_range_end_margin > SMALL_TO:
			triangles += _triangles(figure)
		else:
			assert_gt(figure.visibility_range_end_margin, 1.0, "%s does not blink" % figure.name)
	gut.p("Cold Acre beyond %d m: %d triangles" % [int(SMALL_TO), triangles])
	assert_lt(triangles, FAR_OFF_TRIANGLES)
	var ware: GeometryInstance3D = _farm.get_node(^"Kitchen/Ware")
	assert_eq(ware.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var pieces: GeometryInstance3D = _farm.get_node(^"Yard/Pieces")
	assert_eq(pieces.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "without it the tiles on edge hover")


func test_ash_lies_on_the_farm_as_it_does_on_the_ground() -> void:
	var ground: ShaderMaterial = load("res://src/world/terrain_ground.tres")
	for figure: GeometryInstance3D in _drawn(_farm):
		if not figure is MeshInstance3D:
			continue
		var worn: ShaderMaterial = (figure as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		if worn == null or not worn.shader.resource_path.ends_with("farm_surface.gdshader"):
			continue
		for pair: Array in [[&"ash_photo", &"ash_albedo"], [&"ash_relief", &"ash_normal"], [&"ash_rough", &"ash_arm"]]:
			assert_eq(worn.get_shader_parameter(pair[0]), ground.get_shader_parameter(pair[1]), "%s: %s" % [figure.name, pair[0]])


func test_the_banks_run_out_into_the_ground() -> void:
	var banks: Array = (_farm.get_node(^"Things/Banks") as MeshInstance3D).mesh.surface_get_arrays(0)
	var points: PackedVector3Array = banks[Mesh.ARRAY_VERTEX]
	var lying: PackedVector2Array = banks[Mesh.ARRAY_TEX_UV2]
	var bare: int = 0
	var covered: int = 0
	for index: int in points.size():
		bare += int(lying[index].x < 0.2)
		covered += int(lying[index].x > 0.9)
	assert_gt(bare, points.size() / 8, "their rims are no smooth heap")
	assert_gt(covered, points.size() / 8)


func test_the_curtains_hang_below_the_sill_in_folds() -> void:
	var plan: FarmPlan = FarmPlan.new(_farm.get_node(^"Kitchen").get(&"solids"))
	var sill: float = plan.box("House/Walls/UnderWindow").end.y
	var cloth: Array = (_farm.get_node(^"Kitchen/Cloth") as MeshInstance3D).mesh.surface_get_arrays(0)
	var points: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var window: AABB = plan.box("House/Walls/OverWindow")
	var lowest: float = INF
	var nearest: float = INF
	var furthest: float = -INF
	for index: int in points.size():
		var at: Vector3 = points[index]
		var is_curtain: bool = (
			absf(at.x - window.get_center().x) < window.size.x and at.y > sill - 0.6
			and absf(at.z - FarmDresser.WALL_Z) < 0.2
		)
		if is_curtain:
			lowest = minf(lowest, at.y)
			nearest = minf(nearest, at.z)
			furthest = maxf(furthest, at.z)
	assert_lt(lowest, sill - 0.25, "they hang to below the sill")
	assert_gt(furthest - nearest, 0.06, "in folds")


func test_the_same_farm_is_built_on_every_peer() -> void:
	var other: Node3D = FARM.instantiate()
	add_child_autofree(other)
	for path: NodePath in [^"Walls/House", ^"House/Tiles", ^"Yard/SlidTiles", ^"Kitchen/Ware", ^"Things/Banks"]:
		var mine: Mesh = (_farm.get_node(path) as MeshInstance3D).mesh
		assert_eq((other.get_node(path) as MeshInstance3D).mesh.get_faces(), mine.get_faces(), str(path))


func test_what_was_dragged_left_no_tile_in_its_way() -> void:
	var pieces: MultiMesh = (_farm.get_node(^"Yard/Pieces") as MultiMeshInstance3D).multimesh
	for index: int in pieces.instance_count:
		var at: Vector3 = pieces.get_instance_transform(index).origin
		assert_gt(FarmYard.from_drag(Vector2(at.x, at.z)), 0.4)


## Whoever looks up at the west gable sees the lower side of the tiles that
## reach out over it, and not only their edges against the sky.
func test_from_below_no_tile_of_the_west_gable_is_seen_through() -> void:
	var solids: Node3D = SOLIDS.instantiate()
	autofree(solids)
	var plan: FarmPlan = FarmPlan.new(solids)
	var tiles: Mesh = (_farm.get_node(^"House/Tiles") as MeshInstance3D).mesh
	var faces: PackedVector3Array = tiles.get_faces()
	var counted: int = 0
	for slope: String in ["House/Roof/North", "House/Roof/South"]:
		var at: Transform3D = plan.frame(slope)
		var size: Vector3 = plan.size(slope)
		var length: float = size.z * absf(at.basis.z.z)
		for step: int in range(1, 60):
			var from: Vector3 = at.origin
			from.x += -size.x * 0.5 - 0.03
			from.z += (step / 60.0 - 0.5) * length
			from.y = 0.0
			var first: Vector2 = _first_face(faces, from, Vector3.UP)
			if first.x == INF:
				continue
			counted += 1
			assert_lt(first.y, 0.0, "%s, %d" % [slope, step])
	assert_gt(counted, 90, "they reach out over it nearly everywhere")


func test_no_sky_shows_between_the_tiles_and_the_boards_of_the_west_gable() -> void:
	var solids: Node3D = SOLIDS.instantiate()
	autofree(solids)
	var plan: FarmPlan = FarmPlan.new(solids)
	var timber: PackedVector3Array = (_farm.get_node(^"House/Timber") as MeshInstance3D).mesh.get_faces()
	for slope: String in ["House/Roof/North", "House/Roof/South"]:
		var at: Transform3D = plan.frame(slope)
		for step: int in range(1, 20):
			var from: Vector3 = at.origin + at.basis.z * plan.size(slope).z * (step / 20.0 - 0.5)
			from.x -= plan.size(slope).x * 0.5 + 1.0
			var first: Vector2 = _first_face(timber, from, Vector3.RIGHT)
			assert_almost_eq(first.x, 1.0, 0.06, "%s, %d: right at the gable" % [slope, step])
			assert_lt(first.y, 0.0, "%s, %d" % [slope, step])


## How far from `from` the first face `way` is, INF for none, and how far it
## looks that way too, -1 to 1: under 0 it is drawn for who looks from there.
func _first_face(faces: PackedVector3Array, from: Vector3, way: Vector3) -> Vector2:
	var found: Vector2 = Vector2(INF, 0.0)
	for index: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, way, faces[index], faces[index + 1], faces[index + 2]
		)
		if hit != null and (hit as Vector3).distance_to(from) < found.x:
			var side: Vector3 = faces[index + 2] - faces[index]
			var out: Vector3 = side.cross(faces[index + 1] - faces[index]).normalized()
			found = Vector2((hit as Vector3).distance_to(from), out.dot(way))
	return found


func test_the_roof_is_kept_out_of_the_kitchens_light() -> void:
	var probe: ReflectionProbe = _farm.get_node(^"KitchenProbe")
	assert_true(probe.is_in_group(&"look_probes"))
	assert_eq((_farm.get_node(^"House/Tiles") as MeshInstance3D).layers & probe.reflection_mask, 0)
	assert_ne((_farm.get_node(^"House/Timber") as MeshInstance3D).layers & probe.reflection_mask, 0)


func test_coat_and_box_are_drawn_where_they_are_held() -> void:
	var coat: Node3D = COAT.instantiate()
	add_child_autofree(coat)
	var cloth: AABB = (coat.get_node(^"Figure/Cloth") as MeshInstance3D).get_aabb()
	assert_between(cloth.size.x, 1.2, 2.2)
	assert_lt(cloth.size.y, 0.3, "nobody is in it")
	var box: Node3D = BOX.instantiate()
	add_child_autofree(box)
	var planks: AABB = (box.get_node(^"Figure/Box") as MeshInstance3D).get_aabb()
	assert_almost_eq(planks.get_center().x, 0.0, 0.05)
	assert_between(planks.size.x, 1.2, 1.4)


func test_the_note_has_a_paper_and_a_blank_tag() -> void:
	var note: NoteTag = (load("res://src/story/props/note_tag.tscn") as PackedScene).instantiate()
	add_child_autofree(note)
	var paper: AABB = (note.get_node(^"Looks/Paper") as MeshInstance3D).get_aabb()
	assert_almost_eq(paper.size.x, 0.4, 0.01)
	assert_almost_eq(paper.size.y, 0.3, 0.01)
	assert_not_null(note.get_node_or_null(^"Looks/Tag/Brass"))
