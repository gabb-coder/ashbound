extends GutTest
## The dust over the ground: what it costs, that it follows the ground, and
## that there is none without a screen or where the story listens.

const ASH: AshSettings = preload("res://src/world/scenery/air/default_ash.tres")
const AIR: AirSettings = preload("res://src/world/scenery/air/default_air.tres")
const TERRAIN: TerrainSettings = preload("res://src/world/default_terrain.tres")
const MOST_TRIANGLES: int = 6000


func test_nothing_is_made_without_a_screen() -> void:
	var streams: AshStreams = add_child_autofree(AshStreams.new())
	assert_false(streams.is_processing())
	assert_eq(streams.get_child_count(), 0)


func test_all_the_streams_are_one_small_draw() -> void:
	var streams: MultiMesh = AshStreams.streams(ASH.count)
	assert_eq(streams.mesh.get_surface_count(), 1)
	var corners: PackedInt32Array = streams.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	assert_lte(corners.size() / 3 * ASH.count, MOST_TRIANGLES)
	assert_lt(ASH.web_count, ASH.count)


func test_they_are_gone_before_the_square_or_the_ground_ends() -> void:
	assert_lte(ASH.fades_to, ASH.box * 0.5)
	var known: float = (ASH.ground_side - 1) * ASH.ground_step * 0.5 - ASH.ground_slack
	assert_gte(known, ASH.fades_to)


func test_dust_stays_low_and_thin() -> void:
	assert_lte(ASH.rise * 1.5 + 0.03, 0.3, "under a knee")
	assert_lte(ASH.whirl_opacity, 0.25)
	assert_gte(ASH.whirl_near, 10.0)


func test_the_ground_under_them_is_made_a_little_at_a_time_and_then_kept() -> void:
	var generator: TerrainGenerator = TerrainGenerator.new(TERRAIN, 4871)
	var ground: AshGround = AshGround.new(ASH)
	var eye: Vector2 = Vector2(700.0, -430.0)
	var frames: int = 0
	while ground.picture == null and frames < 100:
		ground.follow(eye, generator)
		frames += 1
	assert_eq(frames, ceili(float(ASH.ground_side) / ASH.ground_rows))
	var kept: ImageTexture = ground.picture
	ground.follow(eye + Vector2(ASH.ground_slack * 0.8, 0.0), generator)
	assert_eq(ground.picture, kept)
	var image: Image = kept.get_image()
	for cell: Vector2i in [Vector2i.ZERO, Vector2i(20, 31), Vector2i(51, 51)]:
		var at: Vector2 = ground.corner + Vector2(cell) * ASH.ground_step
		assert_almost_eq(image.get_pixelv(cell).r, generator.height_at(at.x, at.y), 0.001)


func test_no_whirl_gets_up_or_ends_where_the_story_listens() -> void:
	var whirl: AshWhirl = autofree(AshWhirl.new(ASH, AIR))
	var count: int = 0
	for number: int in 400:
		var from: Vector2 = whirl._start(number, Vector2(50.0, -40.0))
		if from.is_finite():
			count += 1
			assert_false(AIR.is_quiet(from))
			assert_gte(from.distance_to(Vector2(50.0, -40.0)), ASH.whirl_near - 0.01)
	assert_between(count, 20, 250, "now and then")
