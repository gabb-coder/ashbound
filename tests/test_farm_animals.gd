extends AcreCase
## The three blind fetchers of Cold Acre (farm_animals.tscn): their map is
## that of the farm as it stands, they stand at their spots, a ring brings all
## three to dig at whichever wall rang, they hear a walk past the barn in a
## lull and not while they dig, and the wind brings the beaten ones back.

const LOOSE: SoundSet = preload("res://src/audio/sets/impact_tin_loose.tres")
const TIN: SoundSet = preload("res://src/audio/sets/impact_tin.tres")
const ROOF: SoundSet = preload("res://src/audio/sets/impact_tin_roof.tres")
const DIRT_STEP: SoundSet = preload("res://src/audio/sets/footstep_dirt.tres")
const TILE_STEP: SoundSet = preload("res://src/audio/sets/footstep_tile.tres")
const WALKED: float = 0.5
const CROUCHED: float = 0.225
const FIELDS_LAID: SceneryArrangement = preload(
	"res://src/world/story/fields/cold_acre_fields.tres"
)
## The loose sheet, 5 m up the barn's west end.
const SHEET: Vector2 = Vector2(-9.5, 29)
const SHEET_HEIGHT: float = 5.0
## The barn's north wall, and its west one.
const BARN_NORTH: float = 23.5
const BARN_WEST: float = -9.0
const TAG: Vector2 = Vector2(22, 28)
const COAT: Vector2 = Vector2(-12, -6)
## From the west doorway past them to the coat, unheard: along the south wall.
const LANE: Array[Vector2] = [
	Vector2(7, -6), Vector2(4, -0.5), Vector2(-8, 0.5), Vector2(-10.8, -3.9),
]
const CROUCH_PACE: float = 2.0
const STRIDE: float = 0.7
## One holds E at the coat from so far off at most, m.
const COAT_REACH: float = 2.5
const A_WAY_OFF: Vector2 = Vector2(300, -5)
## How far their map reaches each way, m: beyond every place that sees the
## yard but a few between the hills.
const HALF: int = 112


func test_the_map_is_that_of_the_farm_as_it_is_now() -> void:
	var map: SiteNav = farm.site_nav
	assert_true(map.is_of(manager.generator), "the story's valley")
	assert_eq(map.origin, MIDDLE)
	var solids: Node3D = autofree(SOLIDS.instantiate())
	SiteNavBaking.add_fields(solids, FIELDS_LAID, manager.generator, MIDDLE)
	var now: NavigationMeshSourceGeometryData3D = SiteNavBaking.gather(
		manager.generator, MIDDLE, HALF, solids
	)
	assert_eq(
		NavSource.hash_of(now), map.source_hash,
		"bake assets/story/nav/cold_acre.res again (tools/story/bake_site_nav.gd)"
	)
	var sharing: Dictionary[Vector2i, int] = {}
	for index: int in map.mesh.get_polygon_count():
		for edge: Vector2i in NavClean.edges_of(map.mesh.get_polygon(index)):
			sharing[edge] = sharing.get(edge, 0) + 1
	assert_eq(sharing.values().max(), 2, "no ground lies over other ground")


func test_everywhere_they_go_is_on_it_and_joined() -> void:
	var places: Dictionary[String, Vector2] = {
		"coat": COAT, "tag": TAG, "gate": Vector2(-4, 2), "kitchen": Vector2(12, -6),
		"byre": Vector2(-1, -17), "ledge road": Vector2(38, 5), "ledge": LEDGE, "behind the box": Vector2(105, -5),
	}
	for index: int in SPOTS.size():
		places["spot %d" % index] = SPOTS[index]
	for den: Node3D in farm.get_dens():
		var bed: Vector3 = DenPacks.bed_of(den) - MIDDLE
		assert_lt(Vector2(bed.x, bed.z).distance_to(Vector2(-4, -25)), 4.0, "behind the byre")
		places["bed of %s" % den.name] = Vector2(bed.x, bed.z)
	for side: Array in _walls():
		places[side[0]] = side[1] + side[2] * KIND.dig.stand_off
	for name_of: String in places:
		var at: Vector3 = ground_at(places[name_of])
		var there: Vector3 = farm.baker.closest_point(at)
		assert_lt(Vector2(there.x - at.x, there.z - at.z).length(), 0.35, name_of)
		var way: PackedVector3Array = farm.baker.find_path(ground_at(SPOTS[0]), at)
		assert_false(way.is_empty(), name_of)
		if not way.is_empty():
			assert_lt(way[-1].distance_to(there), 0.4, "a way to the %s" % name_of)


func test_they_stand_at_their_spots_and_do_not_go_far() -> void:
	var pack: Array[Monster] = await all_stand()
	await pass_time(0.5)
	assert_eq(pack.size(), 3)
	for index: int in pack.size():
		assert_eq(pack[index].roster_number, NUMBERS[index])
		assert_eq(pack[index].kind, MonsterKinds.FETCHER_BLIND)
		assert_lt(offset_of(pack[index]).distance_to(SPOTS[index]), 0.4)
		assert_almost_eq(pack[index].get_world_position().y, 14.0, 0.1)
	var to_coat: Vector2 = (COAT - SPOTS[0]).normalized()
	var ahead: Vector3 = MonsterMotor.forward_of(pack[0].motor.facing)
	assert_gt(to_coat.dot(Vector2(ahead.x, ahead.z)), 0.99, "its nose to the coat")
	assert_true(farm.minds.coordinator_for(0) == farm.minds.coordinator_for(2), "one pack")
	set_fast(true)
	await _see_it_listen(pack[0])
	await pass_time(20.0)
	for index: int in pack.size():
		assert_eq(pack[index].state, Id.ROAM)
		assert_lt(offset_of(pack[index]).distance_to(SPOTS[index]), KIND.roam_radius + 0.6)


## Both lures, all round; the water house's short sides have room for only two
## and a half, so there one goes round the corner.
func test_a_ring_brings_all_three_to_any_wall_that_rang() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	for side: Array in _walls():
		for index: int in pack.size():
			var out: Vector2 = side[2] * 9.0 + side[2].orthogonal() * (index - 1) * 2.6
			var at: Vector3 = ground_at(side[1] + out)
			_put_animal(pack[index], farm.baker.closest_point(at), 0.0)
			pack[index].set_state(Id.ROAM)
		await pass_time(0.2)
		make(TIN, side[1] + side[2] * 0.05, 1.5)
		var all: bool = await until(func() -> bool: return digging(pack) == 3, 25.0)
		assert_true(all, "%s: %d dig" % [side[0], digging(pack)])
		var nearest: float = INF
		for index: int in pack.size():
			var facing: Vector3 = MonsterMotor.forward_of(pack[index].motor.facing)
			var wall: Vector3 = pack[index].state_param - pack[index].get_world_position()
			assert_gt(facing.dot(Vector3(wall.x, 0, wall.z).normalized()), 0.95, "square to it")
			for other: int in index:
				nearest = minf(nearest, offset_of(pack[index]).distance_to(offset_of(pack[other])))
		assert_gt(nearest, 1.4, "%s: %.2f m apart" % [side[0], nearest])


## The bang is overhead: they do not run round to the sheet's own corner.
func test_the_roof_brings_them_to_the_wall_on_their_side() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	make(ROOF, SHEET, SHEET_HEIGHT)
	var dug: Dictionary[int, Vector2] = {}
	assert_true(await until(func() -> bool:
		for monster: Monster in pack:
			if digging([monster]) == 1:
				dug[monster.roster_number] = offset_of(monster)
		return dug.size() == 3, 25.0), "all three")
	# They come from the north-west: at the wall there, or round its west end.
	for at: Vector2 in dug.values():
		assert_true(at.y < BARN_NORTH or at.x < BARN_WEST, "not behind the barn: %s" % at)


## While the crew looks on, a bang is for the one nearest to it.
func test_a_calm_bang_draws_the_nearest_one_only() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	make(LOOSE, SHEET, SHEET_HEIGHT, 0.8)
	assert_true(await until(func() -> bool: return digging(pack) > 0, 15.0), "one digs")
	assert_eq(pack[2].state, Id.DIG, "Plum does, who stands nearest")
	await pass_time(20.0 - 8.0)
	for index: int in 2:
		assert_eq(pack[index].state, Id.ROAM)
		assert_lt(offset_of(pack[index]).distance_to(SPOTS[index]), 8.0, "the others stay")
	assert_true(await until(func() -> bool:
		return offset_of(pack[2]).distance_to(SPOTS[2]) < KIND.roam_radius + 0.6, 40.0), "and it comes back")
	# Beaten, it leaves it to the next.
	pack[2].give_up()
	make(LOOSE, SHEET, SHEET_HEIGHT, 0.8)
	assert_true(await until(func() -> bool: return digging(pack) > 0, 20.0))
	assert_eq(pack.filter(func(m: Monster) -> bool: return m.state == Id.DIG).size(), 1)


## Crouched along the south wall to the coat, with nothing to draw them off:
## none hears a step, and none comes to sense who it is.
func test_one_lane_past_them_to_the_coat_is_quiet() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	assert_lt(LANE[-1].distance_to(COAT), COAT_REACH)
	var player: Player = person(LANE[0])
	player.get_movement_state().stance = PlayerStance.Kind.CROUCH
	for round_trip: int in 3:
		for leg: int in range(1, LANE.size()):
			var length: float = LANE[leg - 1].distance_to(LANE[leg])
			for step: int in ceili(length / STRIDE):
				var at: Vector2 = LANE[leg - 1].move_toward(LANE[leg], step * STRIDE)
				put(player, at)
				make(TILE_STEP, at, 0.1, CROUCHED)
				await pass_time(STRIDE / CROUCH_PACE)
				for monster: Monster in pack:
					assert_eq(monster.state, Id.ROAM, "%d at %s" % [monster.roster_number, at])
		await pass_time(6.0)
	make(TILE_STEP, LANE[-1], 0.1, WALKED)
	await pass_time(1.0)
	assert_eq(pack[0].state, Id.INVESTIGATE, "a walk there would be heard")


## A walk by, 9 m from the wall they dig at.
func test_a_walk_past_the_barn_is_heard_in_a_lull_only() -> void:
	var from: Vector2 = BARN + Vector2(4, -BARN_HALF.y - KIND.dig.stand_off)
	var pack: Array[Monster] = await all_stand()
	var one: Monster = pack[0]
	_put_animal(one, ground_at(from), PI)
	make(ROOF, from + Vector2(0, 1.35), SHEET_HEIGHT)
	assert_true(await until(func() -> bool: return digging([one]) == 1, 6.0))
	var past: Vector2 = offset_of(one) + Vector2(3, -8.5)
	await pass_time(0.5)
	make(DIRT_STEP, past, 0.1, WALKED)
	await pass_time(0.3)
	assert_eq(digging([one]), 1, "it digs on")
	var listens: bool = await until(
		func() -> bool: return digging([one], MonsterStateId.DIG_LISTENING) == 1, 8.0)
	assert_true(listens, "the lull")
	make(DIRT_STEP, past, 0.1, CROUCHED)
	await pass_time(0.3)
	assert_eq(one.state, Id.DIG, "someone crouched is not heard")
	make(DIRT_STEP, past, 0.1, WALKED)
	await pass_time(0.3)
	assert_eq(one.state, Id.INVESTIGATE, "a walk is")


func test_the_tiles_give_away_a_walk_across_the_yard() -> void:
	var pack: Array[Monster] = await all_stand()
	make(TILE_STEP, SPOTS[1] + Vector2(8, 0), 0.1, CROUCHED)
	await pass_time(0.3)
	assert_eq(pack[1].state, Id.ROAM, "8 m off, crouched")
	make(TILE_STEP, SPOTS[1] + Vector2(8, 0), 0.1, WALKED)
	await pass_time(0.3)
	assert_eq(pack[1].state, Id.INVESTIGATE, "8 m off, walking")


## At the wind: one was killed, one lies behind the byre, one was taken away.
func test_the_wind_brings_back_the_beaten_at_three_quarters() -> void:
	set_fast(true)
	var pack: Array[Monster] = await all_stand()
	person(BARN + Vector2(0, 12))
	Combat.damage_target(pack[0].get_target_id(), 1000.0, &"body", LOCAL)
	pack[1].give_up()
	pack[1].set_state(Id.YIELD)
	pack[2].give_up()
	pack[2].set_state(Id.YIELD, Vector3.ZERO, MonsterStateId.YIELD_LYING)
	assert_true(await until(func() -> bool: return animals.get_animal(9) == null, 5.0))
	assert_eq(status.get(9), StoryPacks.HOME)
	# In sight from the note, the other is left where it lies.
	person(TAG)
	assert_true(await until(func() -> bool:
		return pack[1].state_aux == MonsterStateId.YIELD_LYING, 40.0), "it gets to its bed")
	var bed: Vector3 = DenPacks.bed_of(farm.get_den(1)) - MIDDLE
	assert_lt(offset_of(pack[1]).distance_to(Vector2(bed.x, bed.z)), 1.2)
	assert_eq(status.get(7), StoryPacks.KILLED)
	if animals.get_animal(8) != null:
		await pass_time(KIND.lie_down_seconds)
	animals.call_pack(0, ground_at(BARN), NUMBERS, 0.75)
	assert_true(await until(func() -> bool: return here().size() == 2 and _all_up(), 6.0))
	assert_null(animals.get_animal(7), "the killed stay killed")
	for monster: Monster in here():
		assert_eq(monster.damageable.health, KIND.max_health * 0.75)
		assert_eq(monster.den_index, monster.roster_number - 7, "at home where it lives")
	for bang: int in 8:
		make(ROOF, SHEET, SHEET_HEIGHT)
		await pass_time(3.0)
	assert_eq(digging(here()), 2, "both dig at the barn")
	assert_true(animals.is_quiet(), "and hunt nobody")


## The host is at the start of the valley, 550 m off, a guest at the ledge.
func test_starting_over_with_the_host_far_away() -> void:
	level.free()
	var start: Vector3 = Vector3(-175, 4.5, -303)
	_enter_farm(start)
	assert_true(await until(farm.baker.is_ready, 2.0))
	add_teammate(2, ground_at(LEDGE))
	var host: Player = person(Vector2.ZERO)
	host.global_position = WorldOrigin.to_local(start)
	person(LEDGE, 2)
	var pack: Array[Monster] = await all_stand()
	assert_eq(pack.size(), 3)
	Combat.damage_target(pack[2].get_target_id(), 1000.0, &"body", 2)
	make(TIN, BARN + Vector2(0, -BARN_HALF.y - 0.05), 1.5)
	set_fast(true)
	await pass_time(8.0)
	animals.send_home_all()
	pack = await all_stand()
	assert_eq(pack.filter(func(m: Monster) -> bool: return m.damageable.is_alive()).size(), 2)
	await pass_time(0.5)
	for index: int in 2:
		assert_lt(offset_of(pack[index]).distance_to(SPOTS[index]), 1.0, "at its spot")
		assert_eq(pack[index].damageable.health, KIND.max_health)
		assert_almost_eq(pack[index].get_world_position().y, 14.0, 0.1, "on the ground")
	assert_eq(status.get(9), StoryPacks.KILLED)


## Somebody is near enough for them to stand there and too far off for the
## farm's ground to be made for him: it is made for the animals.
func test_starting_over_makes_their_ground() -> void:
	level.free()
	var start: Vector3 = Vector3(-175, 4.5, -303)
	_enter_farm(start)
	assert_true(await until(farm.baker.is_ready, 2.0))
	add_teammate(2, ground_at(A_WAY_OFF))
	var host: Player = person(Vector2.ZERO)
	host.global_position = WorldOrigin.to_local(start)
	person(A_WAY_OFF, 2)
	var pack: Array[Monster] = await all_stand()
	await pass_time(3.0)
	pack = here()
	assert_eq(pack.size(), 3)
	for index: int in pack.size():
		assert_almost_eq(pack[index].get_world_position().y, 14.0, 0.1, "on the ground")
		assert_eq(pack[index].state, Id.ROAM)


static func _put_animal(monster: Monster, at: Vector3, yaw: float) -> void:
	monster.global_position = WorldOrigin.to_local(at)
	monster.motor.facing = yaw
	monster.velocity = Vector3.ZERO


func _all_up() -> bool:
	return here().all(func(monster: Monster) -> bool: return not monster.has_given_up())


## The barn's and the water house's walls: name, middle, the way it faces.
static func _walls() -> Array[Array]:
	var walls: Array[Array] = []
	for tin: Array in [["barn", BARN, BARN_HALF], ["water house", WATER, WATER_HALF]]:
		for side: Array in [
			["north", Vector2.UP], ["east", Vector2.RIGHT],
			["south", Vector2.DOWN], ["west", Vector2.LEFT],
		]:
			var out: Vector2 = side[1]
			walls.append(["%s's %s wall" % [tin[0], side[0]], tin[1] + out * tin[2], out])
	return walls


## As it stands it casts its head about, its body still.
func _see_it_listen(monster: Monster) -> void:
	var facing: float = monster.motor.facing
	var left: float = 0.0
	var right: float = 0.0
	for tick: int in roundi(KIND.roam_pause_min * 0.8 * 60.0):
		await get_tree().physics_frame
		left = maxf(left, monster.head_yaw)
		right = minf(right, monster.head_yaw)
	assert_gt(left - right, deg_to_rad(KIND.pause_sweep), "its head goes from side to side")
	assert_almost_eq(monster.motor.facing, facing, 0.05, "and its body does not")
	for other: String in ["fetcher", "ashmaw"]:
		var archetype: MonsterArchetype = load("res://src/enemies/archetypes/%s.tres" % other)
		assert_eq(archetype.pause_sweep, 0.0, "only the blind do")
		assert_null(archetype.dig, "or dig")
