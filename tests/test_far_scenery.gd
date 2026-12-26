extends SceneryCase
## What stands in chunks nobody has loaded is as solid to a ray as what is
## loaded: the same point, the same surface, on every peer.

const SEED: int = 77
## Open land with a place, walls, trees and boulders in it.
const FIRST: Vector2i = Vector2i(5, -9)
const LAST: Vector2i = Vector2i(9, -5)
const RAYS: int = 500
const SAME: float = 0.01
## A point this near to a face is on it, m: what is left of a place some
## hundreds of metres off in the engine's numbers.
const ON_FACE: float = 0.0002
const KEYS: Array[String] = [
	"position", "normal", "collider", "collider_id", "rid", "shape", "face_index",
]
const DUMMY_SCENE: PackedScene = preload("res://src/enemies/target_dummy.tscn")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")

var _manager: ChunkManager
var _space: PhysicsDirectSpaceState3D
var _seed_before: int
var _landed: Array[HitscanResult] = []


func before_each() -> void:
	_seed_before = GameState.ground_seed
	GameState.ground_seed = SEED
	WorldOrigin.reset()
	_landed.clear()
	_manager = ChunkManager.new()
	_manager.scenery_rules = rules
	add_child(_manager)
	# What is loaded is this test's to say.
	_manager.set_physics_process(false)
	_manager.set_process(false)
	_space = get_tree().root.find_world_3d().direct_space_state


func after_each() -> void:
	_manager.free()
	GameState.world_kind = GameState.WorldKind.FREE
	GameState.ground_seed = _seed_before
	WorldOrigin.reset()


func _load_all() -> void:
	for coord: Vector2i in coords(FIRST, LAST):
		var middle: Vector2 = SceneryPlan.chunk_area(coord).get_center()
		_manager.require(Vector3(middle.x, 0.0, middle.y))
	await wait_physics_frames(2)


## Half of them at something solid, the rest anywhere.
func _rays() -> Array[PackedVector3Array]:
	var draw: RandomNumberGenerator = RandomNumberGenerator.new()
	draw.seed = 9
	var area: Rect2 = SceneryPlan.chunk_area(FIRST).merge(SceneryPlan.chunk_area(LAST - Vector2i.ONE))
	area = area.grow(-1.0)
	var rays: Array[PackedVector3Array] = []
	var solids: Array[Vector3] = []
	for coord: Vector2i in coords(FIRST, LAST):
		for box: Transform3D in _manager.scenery.cell(coord).boxes:
			solids.append(box.origin)
	while rays.size() < RAYS:
		var from: Vector3 = _over_ground(_in(area, draw), draw.randf_range(0.4, 6.0))
		var to: Vector3 = _over_ground(_in(area, draw), draw.randf_range(0.0, 6.0))
		if rays.size() % 2 == 0:
			var solid: Vector3 = solids[draw.randi() % solids.size()]
			to = from + (solid - from) * 1.2
			if from.distance_to(solid) > 60.0 or not area.has_point(Vector2(to.x, to.z)):
				continue
		rays.append(PackedVector3Array([from, to]))
	return rays


func _in(area: Rect2, draw: RandomNumberGenerator) -> Vector2:
	return area.position + area.size * Vector2(draw.randf(), draw.randf())


func _over_ground(at: Vector2, over: float) -> Vector3:
	return Vector3(at.x, _manager.generator.ground_height(at.x, at.y) + over, at.y)


func test_a_ray_meets_the_same_whether_the_land_is_loaded_or_not() -> void:
	var rays: Array[PackedVector3Array] = _rays()
	var far: Array[Dictionary] = []
	for ray: PackedVector3Array in rays:
		far.append(WorldRay.cast(_space, ray[0], ray[1]))
	assert_eq(_manager.chunk_count(), 0, "with nothing loaded")
	await _load_all()
	var wrong: Array[String] = []
	var solids: int = 0
	for index: int in rays.size():
		var near: Dictionary = WorldRay.cast(_space, rays[index][0], rays[index][1])
		if near.is_empty() != far[index].is_empty():
			wrong.append("%s: only one is met" % rays[index])
		elif not near.is_empty():
			if near["position"].distance_to(far[index]["position"]) > SAME:
				wrong.append("%v and %v" % [near["position"], far[index]["position"]])
			var stood: StaticBody3D = near["collider"]
			if stood is not TerrainChunk:
				solids += 1
				if SurfaceMaterial.of(stood) != SurfaceMaterial.of(far[index]["collider"]):
					wrong.append("%v is of something else" % near["position"])
				if near["normal"].distance_to(far[index]["normal"]) > SAME:
					# A ray that comes in on the very edge of a box is on two of its
					# faces, and rounding says which of them it is told.
					var faces: PackedVector3Array = _faces_at(near["position"])
					if not (_is_one(near["normal"], faces) and _is_one(far[index]["normal"], faces)):
						wrong.append("%v faces elsewhere" % near["position"])
	assert_eq(wrong, [])
	assert_gt(solids, RAYS / 5, "and many a ray met something that stands there")


func _is_one(normal: Vector3, faces: PackedVector3Array) -> bool:
	return Array(faces).any(
		func(face: Vector3) -> bool: return face.distance_to(normal) < SAME
	)


## Which way the faces look that go through `at`, of everything solid there.
func _faces_at(at: Vector3) -> PackedVector3Array:
	var cell: SceneryCell = _manager.scenery.cell(TerrainSettings.chunk_at(at.x, at.z))
	var faces: PackedVector3Array = PackedVector3Array()
	for index: int in cell.boxes.size():
		var local: Vector3 = cell.boxes[index].affine_inverse() * at
		var out: Vector3 = local.abs() - cell.halves[index]
		if maxf(out.x, maxf(out.y, out.z)) > ON_FACE:
			continue
		for axis: int in 3:
			if absf(out[axis]) < ON_FACE:
				faces.append(cell.boxes[index].basis[axis] * signf(local[axis]))
	return faces


func test_what_is_met_far_off_tells_all_the_engine_would() -> void:
	var hit: Dictionary = _hit_on_something()
	for key: String in KEYS:
		assert_has(hit, key)
	assert_eq(hit.size(), KEYS.size())
	assert_eq(hit["rid"], RID())
	assert_eq(hit["face_index"], -1)
	var carrier: Node3D = hit["collider"]
	assert_eq(carrier.get_parent(), _manager, "so that a mark on it moves with the world")
	assert_eq(hit["collider_id"], carrier.get_instance_id())
	assert_false(carrier.has_method(&"surface_at"))
	assert_eq(str(carrier.name), "Far_%s" % SurfaceMaterial.of(carrier).id)
	assert_ne(SurfaceMaterial.of(carrier), TERRAIN.soil)


## What the first solid thing of the first chunk that has one gives a ray from
## above.
func _hit_on_something() -> Dictionary:
	var middle: Vector3 = _something()
	return WorldRay.cast(
		_space, WorldOrigin.to_local(middle + Vector3.UP * 12.0),
		WorldOrigin.to_local(middle + Vector3.DOWN * 12.0)
	)


func _something() -> Vector3:
	return _manager.scenery.cell(FIRST + Vector2i.ONE).boxes[0].origin


func test_it_stays_where_it_is_when_the_origin_moves() -> void:
	var before: Vector3 = _hit_on_something()["position"]
	WorldOrigin.update_origin(Vector3(512.0, 0.0, -512.0))
	var after: Vector3 = _hit_on_something()["position"]
	assert_ne(before, after)
	assert_almost_eq(WorldOrigin.to_world(after), before, Vector3.ONE * SAME)


func test_a_ray_that_may_miss_it_does() -> void:
	var middle: Vector3 = _something()
	var from: Vector3 = middle + Vector3(0.0, 12.0, 0.0)
	var to: Vector3 = middle + Vector3(0.0, 0.1, 0.0)
	assert_false(WorldRay.cast(_space, from, to).is_empty())
	assert_true(WorldRay.is_blocked(_space, from, to))
	assert_false(WorldRay.is_blocked(_space, from, to, false))
	assert_true(WorldRay.cast(_space, from, to, PhysicsLayers.HITBOX).is_empty())


func test_a_round_high_over_the_hills_asks_nobody_what_stands_there() -> void:
	var from: Vector3 = Vector3(400.0, 200.0, -500.0)
	assert_false(WorldRay.is_blocked(_space, from, from + Vector3(900.0, 0.0, 0.0)))
	assert_false(_manager.scenery.has_cell(TerrainSettings.chunk_at(700.0, -500.0)))
	assert_eq(WorldRay.far_scenery.count(), 0)


func test_what_is_loaded_answers_for_itself() -> void:
	var middle: Vector3 = _something()
	_hit_on_something()
	_manager.require(middle)
	await wait_physics_frames(2)
	var hit: Dictionary = _hit_on_something()
	var body: StaticBody3D = hit["collider"] as StaticBody3D
	assert_not_null(body)
	assert_true(body.get_parent() is TerrainChunk)
	assert_ne(hit["rid"], RID())


func test_another_world_has_its_own() -> void:
	var before: Vector3 = _hit_on_something()["position"]
	var far: WeakRef = weakref(WorldRay.far_scenery)
	var plan: WeakRef = weakref(_manager.scenery)
	GameState.ground_seed = STORY_SEED
	assert_null(far.get_ref(), "the old one is gone")
	assert_null(plan.get_ref(), "and so is its plan")
	assert_ne(_hit_on_something()["position"], before)
	var old: SceneryPlan = _manager.scenery
	GameState.world_kind = GameState.WorldKind.STORY
	assert_ne(_manager.scenery, old, "the same seed in the story is another world")
	assert_eq(_manager.scenery.layout, rules.story_layout)
	_manager.get_parent().remove_child(_manager)
	assert_null(WorldRay.far_scenery)
	add_child(_manager)
	assert_not_null(WorldRay.far_scenery)


## Somewhere a level shot is stopped by one thing between two people who could
## see each other without it: [from, to].
func _line_through_something() -> PackedVector3Array:
	var plan: SceneryPlan = _manager.scenery
	for coord: Vector2i in coords(FIRST, LAST):
		var cell: SceneryCell = plan.cell(coord)
		for index: int in cell.boxes.size():
			var middle: Vector3 = cell.boxes[index].origin
			if top(cell, index) < plan.ground.ground_height(middle.x, middle.z) + 2.2:
				continue
			for turn: int in 8:
				var away: Vector2 = Vector2.from_angle(turn * TAU / 8.0) * 6.0
				var at: Vector2 = Vector2(middle.x, middle.z)
				var from: Vector3 = _over_ground(at - away, 1.6)
				var to: Vector3 = _over_ground(at + away, 1.6)
				var met: Dictionary = WorldRay.far_scenery.cast(from, to)
				if (
					absf(from.y - to.y) < 0.8 and not met.is_empty()
					and met["position"].distance_to(from.lerp(to, 0.5)) < 1.6
					and not WorldRay.far_ground.cast(from, to).is_finite()
					and WorldRay.far_scenery.cast(to, from + (to - from) * 0.8).is_empty()
				):
					return [from, to]
	return []


func test_nobody_is_hit_through_a_wall_that_is_not_loaded() -> void:
	var line: PackedVector3Array = _line_through_something()
	assert_eq(line.size(), 2)
	var dummy: Node3D = DUMMY_SCENE.instantiate()
	add_child_autofree(dummy)
	var head: Hitbox = dummy.get_node("Damageable").get_hitboxes(&"head")[0]
	dummy.global_position = line[1] - (head.global_position - dummy.global_position)
	await wait_physics_frames(2)
	var aim: Vector3 = line[0].direction_to(head.global_position)
	var verdicts: Array[int] = []
	var points: Array[Vector3] = []
	# First as the peer sees it who is far from there, then as the one who is
	# not.
	for is_loaded: bool in [false, true]:
		if is_loaded:
			await _load_all()
		verdicts.append(HitValidator.validate(head, line[0], aim, RIFLE))
		points.append(_fly(line[0], aim))
	var refused: int = HitValidator.Verdict.NO_LINE_OF_SIGHT
	assert_eq(verdicts, [refused, refused], "the host takes no such hit")
	assert_almost_eq(points[0], points[1], Vector3.ONE * SAME)
	assert_lt(points[0].distance_to(line[0]), 8.0, "and the round goes no further")
	var beside: Vector3 = line[0].lerp(head.global_position, 0.8)
	assert_eq(
		HitValidator.validate(head, beside, beside.direction_to(head.global_position), RIFLE),
		HitValidator.Verdict.ACCEPTED, "from this side of it, it does",
	)


## Where a round fired from `from` lands.
func _fly(from: Vector3, aim: Vector3) -> Vector3:
	var rounds: RoundSimulator = RoundSimulator.new()
	add_child_autofree(rounds)
	rounds.set_physics_process(false)
	_landed.clear()
	rounds.round_landed.connect(func(
		_shot: Shot, hit: HitscanResult, _velocity: Vector3, _owned: bool
	) -> void: _landed.append(hit))
	rounds.launch(Shot.create(WorldOrigin.to_world(from), aim, 0.0, RIFLE, 1))
	for step: int in 60:
		if _landed.is_empty():
			rounds._physics_process(1.0 / 60.0)
	return _landed[0].end_position if not _landed.is_empty() else Vector3.INF
