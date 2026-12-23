extends StreamingCase
## The level and the open ground round it as one world: the real main scene.

const MAIN_SCENE: PackedScene = preload("res://src/main.tscn")
const SANDBOX_SCENE: PackedScene = preload("res://src/world/sandbox.tscn")
const NAV: NavBakeSettings = preload("res://src/world/default_nav_bake.tres")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
## A bake takes no more physics frames than this.
const BAKE_FRAMES: int = 600
## Just inside the pad's edge, and the seconds it takes to walk well past it.
const NEAR_EDGE: Vector3 = Vector3(124.0, 0.05, 20.0)
const WALK_SECONDS: float = 3.0


func after_each() -> void:
	Input.action_release(&"move_forward")
	GameState.menu_open = false
	super()


func test_the_levels_ground_is_just_the_pad() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	var ground: CSGBox3D = sandbox.get_node("Ground")
	var low: Vector3 = ground.position - ground.size * 0.5
	assert_eq(Rect2(low.x, low.z, ground.size.x, ground.size.z), TERRAIN.pad)
	assert_eq(low.y + ground.size.y, 0.0, "level with the open ground, m")
	sandbox.free()


## The time for new ground runs from when solid ground starts on its share.
func test_drawn_ground_has_its_turn_right_after_solid_ground() -> void:
	var main: Node = MAIN_SCENE.instantiate()
	var solid: Node = main.get_node("ChunkManager")
	assert_eq(main.get_node("TerrainView").get_index(), solid.get_index() + 1)
	assert_not_null(main.get_node_or_null("GroundVeil"))
	main.free()


func test_the_monsters_ground_is_all_the_levels_own() -> void:
	for bounds: AABB in [NAV.default_bounds, NavBakeSettings.new().default_bounds]:
		var area: Rect2 = Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
		assert_true(TERRAIN.pad.encloses(area), str(area))


func test_streamed_ground_changes_nothing_about_where_monsters_go() -> void:
	var sandbox: Node3D = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	var alone: NavigationMesh = await _bake(sandbox)
	stream()
	GameState.set_player_position(LOCAL, NEAR_EDGE)
	settle()
	assert_gt(manager.chunk_count(), 0)
	var with_ground: NavigationMesh = await _bake(sandbox)
	assert_gt(alone.get_polygon_count(), 0)
	assert_eq(with_ground.get_vertices(), alone.get_vertices())
	assert_eq(with_ground.get_polygon_count(), alone.get_polygon_count())


func test_walking_off_the_arena_onto_the_open_ground() -> void:
	var main: Node = MAIN_SCENE.instantiate()
	add_child_autofree(main)
	await wait_physics_frames(2)
	var menu: LobbyMenu = main.get_node("LobbyMenu")
	menu.set_open(false)
	var spawner: PlayerSpawner = main.get_node("Players")
	var player: Player = spawner.get_local_player()
	player.global_position = NEAR_EDGE
	player.apply_look(Vector2(PI * 0.5, 0.0))
	await wait_physics_frames(20)
	Input.action_press(&"move_forward")
	var solid: ChunkManager = main.get_node("ChunkManager")
	var furthest_off: float = 0.0
	for tick: int in ceili(WALK_SECONDS * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var at: Vector3 = player.get_world_position()
		furthest_off = maxf(furthest_off, absf(at.y - solid.ground_height(at)))
	assert_gt(player.get_world_position().x, TERRAIN.pad.end.x + 3.0, "on the open ground, m")
	assert_lt(furthest_off, 0.15, "never fell or was thrown up at the seam, m")
	assert_eq(solid.late_builds, 0)
	assert_false((main.get_node("GroundVeil") as GroundVeil).is_down())


func test_embers_start_over_when_the_origin_leaves_them_behind() -> void:
	var sandbox: Node3D = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	var embers: GPUParticles3D = sandbox.get_node("AmbientEmbers")
	# Starting over is what turns them on again.
	embers.emitting = false
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	assert_true(embers.emitting)


func _bake(root: Node3D) -> NavigationMesh:
	var baker: NavBaker = NavBaker.new()
	add_child(baker)
	baker.start(root, NAV.default_bounds)
	var frames: int = 0
	while not baker.is_ready() and frames < BAKE_FRAMES:
		await get_tree().physics_frame
		frames += 1
	assert_true(baker.is_ready())
	var mesh: NavigationMesh = baker._navigation_mesh
	baker.free()
	return mesh
