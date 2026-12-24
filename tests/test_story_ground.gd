extends StreamingCase
## The story's own ground: its seed and its levelled places, there exactly
## while the story is played, on the host and on a guest.

const FREE: GameState.WorldKind = GameState.WorldKind.FREE
const STORY: GameState.WorldKind = GameState.WorldKind.STORY
const SITES: SiteLayout = preload("res://src/world/sites/story_sites.tres")
const EVERYTHING_LEVEL: float = 21.0


func before_each() -> void:
	super()
	GameState.world_kind = FREE


func after_each() -> void:
	GameState.world_kind = FREE
	super()


## A layout with one place, over all of chunk FAR.
func _layout(ground_seed: int) -> SiteLayout:
	var stamp: SiteStamp = SiteStamp.new()
	stamp.id = &"there"
	stamp.centre = (Vector2(FAR) + Vector2.ONE * 0.5) * CHUNK
	stamp.level = EVERYTHING_LEVEL
	stamp.inner_radius = 60.0
	stamp.blend = 100.0
	var layout: SiteLayout = SiteLayout.new()
	layout.world_seed = ground_seed
	layout.stamps = [stamp]
	return layout


func _stream_with(layout: SiteLayout) -> void:
	manager = ChunkManager.new()
	manager.story_sites = layout
	add_child(manager)


func _solid_height_at(at: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = get_tree().root.find_world_3d().direct_space_state
	var from: Vector3 = Vector3(at.x, 100.0, at.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 200.0, PhysicsLayers.WORLD
	)
	var hit: Dictionary = space.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else NAN


func test_free_roam_has_no_places_even_on_their_ground() -> void:
	_stream_with(_layout(SEED))
	assert_null(manager.generator.layout)
	assert_eq(manager.ground_height(on_ground(FAR)), GroundFixtures.ground(SEED).ground_height(
		on_ground(FAR).x, on_ground(FAR).z))


func test_the_story_has_them_only_on_the_ground_they_were_fitted_to() -> void:
	GameState.world_kind = STORY
	_stream_with(_layout(SEED + 1))
	assert_null(manager.generator.layout)
	GameState.ground_seed = SEED + 1
	assert_eq(manager.ground_height(on_ground(FAR)), EVERYTHING_LEVEL)
	assert_eq(manager.surface_at(manager.ground_normal(on_ground(FAR))), GroundFixtures.SETTINGS.soil)


## As on a guest whose host plays the story on the ground it had already.
func test_solid_ground_rays_and_checks_change_with_the_kind_of_world() -> void:
	var at: Vector3 = on_ground(FAR)
	GameState.set_player_position(LOCAL, at)
	_stream_with(_layout(SEED))
	settle()
	assert_eq(manager.chunk_count(), 9)
	GameState.world_kind = STORY
	assert_eq(unloaded.size(), 9, "all the old ground went")
	assert_true(manager.has_chunk(FAR), "what the player stands on came at once")
	await wait_physics_frames(1)
	assert_almost_eq(_solid_height_at(at), EVERYTHING_LEVEL, 0.001)
	assert_eq(WorldRay.far_ground.generator, manager.generator)
	var surroundings: WorldSurroundings = WorldSurroundings.new(
		get_viewport().find_world_3d(), load("res://src/net/default_movement_limits.tres"),
		load("res://src/player/default_movement_settings.tres")
	)
	assert_eq(surroundings.ground_height(at), EVERYTHING_LEVEL, "the host judges by it")
	settle()
	GameState.world_kind = FREE
	await wait_physics_frames(1)
	assert_almost_eq(_solid_height_at(at), at.y, 0.01, "and back")
	assert_eq(manager.late_builds, 0)


func test_another_kind_of_world_on_the_same_ground_makes_nothing_anew() -> void:
	GameState.set_player_position(LOCAL, on_ground(FAR))
	_stream_with(_layout(SEED + 1))
	settle()
	GameState.world_kind = STORY
	assert_eq(unloaded.size(), 0)


## What the story adds to the world is made as the kind is heard of, and
## stands on the ground there is by then: that has to be the host's already.
func test_whoever_hears_of_the_kind_finds_the_hosts_ground_there() -> void:
	_stream_with(_layout(SEED + 5))
	var heights: Array[float] = []
	var listen: Callable = func(_kind: int) -> void:
		heights.append(GameState.ground_seed)
		heights.append(ChunkManager.active.ground_height(on_ground(FAR)))
	EventBus.world_kind_changed.connect(listen)
	assert_eq(NetManager.join_game("127.0.0.1", 47839), OK)
	NetManager._take_world_seed(SEED + 5, STORY)
	NetManager._take_world_seed(SEED + 5, STORY)
	EventBus.world_kind_changed.disconnect(listen)
	assert_eq(heights, [float(SEED + 5), EVERYTHING_LEVEL] as Array[float], "once, and at once")


func test_whoever_hears_of_the_ground_finds_the_kind_there() -> void:
	var seen: Array[int] = []
	var listen: Callable = func(_seed: int) -> void: seen.append(GameState.world_kind)
	EventBus.ground_seed_changed.connect(listen)
	GameState.enter_world(STORY, SEED + 5)
	GameState.enter_world(FREE, SEED)
	GameState.enter_world(FREE, SEED)
	EventBus.ground_seed_changed.disconnect(listen)
	assert_eq(seen, [STORY, FREE] as Array[int])


func test_a_guest_has_its_hosts_ground_places_and_all() -> void:
	_stream_with(_layout(SEED + 5))
	assert_eq(NetManager.join_game("127.0.0.1", 47839), OK)
	NetManager._take_world_seed(SEED + 5, STORY)
	assert_eq(manager.generator.layout, manager.story_sites)
	assert_eq(manager.ground_height(on_ground(FAR)), EVERYTHING_LEVEL)


func test_the_story_is_played_on_its_own_ground_and_gives_free_roam_its_own_back() -> void:
	var ground: StoryGround = StoryGround.new()
	ground.suit(FREE)
	assert_eq(GameState.ground_seed, SEED, "free roam is left alone")
	ground.suit(STORY)
	assert_eq(GameState.ground_seed, SITES.world_seed)
	assert_eq(GameState.world_kind, STORY)
	ground.suit(STORY)
	ground.suit(FREE)
	assert_eq(GameState.ground_seed, SEED)


## A guest of someone's story that goes on alone was given its ground by them.
func test_free_roam_after_someone_elses_story_is_on_ground_of_its_own() -> void:
	GameState.ground_seed = SITES.world_seed
	GameState.world_kind = STORY
	StoryGround.new().suit(FREE)
	assert_ne(GameState.ground_seed, SITES.world_seed)
	assert_between(GameState.ground_seed, 1, GameState.MAX_WORLD_SEED)
