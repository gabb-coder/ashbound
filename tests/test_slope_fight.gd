extends FarmCase
## A seeing fetcher with its real brain hunts, circles and bites a player on
## real ground of 0 to 30 degrees, from above, from below and from the side,
## over a walking map baked there: its lunges land as they do on the flat, and
## it stays on the ground.

const SLOPES: Array[float] = [0.0, 10.0, 20.0, 25.0, 30.0]
const HALF: int = 24
const AWAY: float = 11.0
const WATCH_SECONDS: float = 14.0


func test_it_hunts_and_bites_on_a_hill() -> void:
	level.hide()
	for wanted: float in SLOPES:
		var place: SlopeGround.Place = SlopeGround.find(
			manager.generator, [wanted] as Array[float])[0]
		assert_not_null(place)
		var packs: MonsterPacks = await _ground_at(place)
		if packs == null:
			continue
		for way: Vector3 in [place.up, -place.up, place.up.cross(Vector3.UP)]:
			await _fight(packs, place, way)
		packs.free()


func _ground_at(place: SlopeGround.Place) -> MonsterPacks:
	var middle: Vector3 = Vector3(roundf(place.at.x), place.at.y, roundf(place.at.z))
	move_origin(middle)
	GameState.set_player_position(HOST, middle)
	settle()
	var packs: MonsterPacks = MonsterPacks.new()
	packs.automatic = false
	packs.archetype = MonsterPacks.FETCHER
	packs.den_group = &"no_dens"
	packs.bake_delay_seconds = 0.0
	packs.site_nav = SiteNavBaking.bake(
		manager.generator, middle, HALF, null, preload("res://src/world/default_nav_bake.tres")
	)
	add_child(packs)
	for frame: int in 60:
		if packs.baker.is_ready():
			return packs
		await get_tree().physics_frame
	fail_test("no map at %.0f degrees" % place.slope)
	return null


func _fight(packs: MonsterPacks, place: SlopeGround.Place, way: Vector3) -> void:
	Combat.player_health.reset()
	var player: Player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.set_process(false)
	player.set_physics_process(false)
	player.global_position = WorldOrigin.to_local(_on_land(place.at))
	var from: Vector3 = _on_land(place.at + way * AWAY)
	var monster: Monster = packs.spawn_here(-1, from, MonsterMotor.yaw_of(-way))
	var strikes: Array[int] = [0]
	monster.state_entered.connect(
		func(state: int, _at: float, _param: Vector3, _aux: int, _late: float) -> void:
			strikes[0] += 1 if state == Id.STRIKE else 0)
	var bites: int = 0
	var health: float = Combat.player_health.get_health(HOST)
	var first: float = NAN
	var gap: float = 0.0
	var airborne: int = 0
	for tick: int in roundi(WATCH_SECONDS * 60.0):
		await get_tree().physics_frame
		var at: Vector3 = monster.get_world_position()
		gap = maxf(gap, absf(at.y - manager.generator.height_at(at.x, at.z)))
		airborne += 0 if monster.leg.standing or tick < 5 else 1
		var now: float = Combat.player_health.get_health(HOST)
		if now < health:
			bites += 1
			first = tick / 60.0 if is_nan(first) else first
			Combat.player_health.reset()
			now = Combat.player_health.get_health(HOST)
		health = now
	gut.p("FIGHT %4.1f deg from %s: %d strikes, %d bites, first at %.1f s, airborne %d, off ground %.3f m" % [
		place.slope, "above" if way == place.up else ("below" if way == -place.up else "the side"),
		strikes[0], bites, first, airborne, gap
	])
	assert_gt(bites, 0)
	assert_gte(bites, strikes[0] - 1, "every lunge at someone standing still lands")
	assert_lt(gap, 0.15)
	Combat.enemies.despawn(monster)
	player.free()
	await get_tree().process_frame


func _on_land(at: Vector3) -> Vector3:
	return Vector3(at.x, manager.generator.height_at(at.x, at.z), at.z)
