extends StreamingCase
## What streamed ground is made of where it is struck or trodden on: rock
## where it is steep and soil where it is not, loaded or not.

const DIRT: SurfaceMaterial = preload("res://src/world/surfaces/dirt.tres")
const STONE: SurfaceMaterial = preload("res://src/world/surfaces/stone.tres")
const RIFLE: WeaponData = preload("res://src/weapons/rifle.tres")
## A chunk with a cliff in it.
const ROCKY: Vector2i = Vector2i(23, -7)


func _steep() -> Vector3:
	return Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(50.0))


## A place in chunk ROCKY where the ground is made of `surface`, canonical.
func _place_of(surface: SurfaceMaterial) -> Vector3:
	for z: int in range(4, CHUNK - 4):
		for x: int in range(4, CHUNK - 4):
			var at: Vector3 = Vector3(ROCKY.x * CHUNK + x + 0.4, 0.0, ROCKY.y * CHUNK + z + 0.3)
			var normal: Vector3 = manager.ground_normal(at)
			if manager.surface_at(normal) == surface:
				at.y = manager.ground_height(at)
				return at
	fail_test("no %s in the chunk" % surface.id)
	return Vector3.ZERO


func _cast_down(at: Vector3) -> Dictionary:
	return WorldRay.cast(
		get_tree().root.find_world_3d().direct_space_state,
		at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0,
	)


func test_a_chunk_and_unloaded_ground_answer_by_how_steep_they_are() -> void:
	GameState.set_player_position(LOCAL, on_ground(ROCKY))
	stream()
	var chunk: TerrainChunk = manager._chunks[ROCKY]
	for ground: Object in [chunk, manager]:
		assert_eq(SurfaceMaterial.at(ground, Vector3.UP), DIRT)
		assert_eq(SurfaceMaterial.at(ground, _steep()), STONE)


func test_anything_else_is_what_it_is_tagged_whichever_way_it_faces() -> void:
	var wall: StaticBody3D = autofree(StaticBody3D.new())
	wall.set_meta(SurfaceMaterial.META_KEY, STONE)
	assert_eq(SurfaceMaterial.at(wall, Vector3.UP), STONE)
	assert_eq(SurfaceMaterial.at(wall, _steep()), STONE)
	assert_null(SurfaceMaterial.at(null, Vector3.UP))


func test_a_ray_finds_the_surface_there_whether_or_not_it_is_loaded() -> void:
	stream()
	for surface: SurfaceMaterial in [DIRT, STONE]:
		var at: Vector3 = _place_of(surface)
		var far: Dictionary = _cast_down(at)
		assert_eq(far["collider"], manager)
		assert_eq(SurfaceMaterial.at(far["collider"], far["normal"]), surface)
	manager.require(on_ground(ROCKY))
	await wait_physics_frames(1)
	for surface: SurfaceMaterial in [DIRT, STONE]:
		var near: Dictionary = _cast_down(_place_of(surface))
		assert_true(near["collider"] is TerrainChunk)
		assert_eq(SurfaceMaterial.at(near["collider"], near["normal"]), surface)


func test_a_round_marks_rock_as_rock_even_where_nothing_is_loaded() -> void:
	stream()
	var effects: ImpactEffects = ImpactEffects.new()
	add_child_autofree(effects)
	var sounds: Array[SoundSet] = []
	var hear: Callable = func(sound: SoundSet, _at: Vector3, _loud: float, _maker: int) -> void:
		sounds.append(sound)
	EventBus.noise_made.connect(hear)
	for surface: SurfaceMaterial in [STONE, DIRT]:
		sounds.clear()
		var at: Vector3 = _place_of(surface)
		var hit: HitscanResult = HitscanResult.new()
		hit.did_hit = true
		hit.collider = manager
		hit.end_position = at
		hit.normal = manager.ground_normal(at)
		effects.show_impact(hit, Vector3.DOWN * 300.0, RIFLE)
		assert_has(sounds, surface.impact_sound, String(surface.id))
	EventBus.noise_made.disconnect(hear)
	for child: Node in get_tree().root.get_children():
		if child is ImpactBurst:
			child.free()


func test_feet_find_what_they_tread_on() -> void:
	stream()
	manager.require(on_ground(ROCKY))
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 0
	add_child_autofree(body)
	var foley: PlayerFoley = PlayerFoley.new()
	autofree(foley)
	foley.settings = load("res://src/player/default_foley_settings.tres")
	await wait_physics_frames(1)
	for surface: SurfaceMaterial in [DIRT, STONE]:
		body.global_position = _place_of(surface)
		assert_eq(foley.surface_under(body), surface)
