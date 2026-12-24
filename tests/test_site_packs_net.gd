extends EnemySyncCase
## Monsters of a second place across a real connection: a client is told of
## them as of any other, early or late, with their kind, number and what they
## do, keeps its copies in its one container, and draws one that digs just as
## the host has it.

const NUMBER: int = 8
const SEED: int = 77
## Long enough for the client's clock, its view delay and a first pose, ticks.
const DRAW_TICKS: int = 150
const WALL: Vector3 = Vector3(1.3, 0.2, 0.0)

var _site: MonsterPacks


func before_each() -> void:
	await super()
	_site = MonsterPacks.new()
	_site.name = "Farm"
	_site.automatic = false
	_site.den_group = &"no_dens"
	_site.site_nav = load("res://tests/support/test_farm_nav.res")
	add_child_autofree(_site)


func test_a_client_is_told_of_a_second_places_monsters_early_and_late() -> void:
	var digger: Monster = Combat.enemies.spawn(
		MonsterKinds.FETCHER_BLIND, -1, MOVER_AT, MOVER_YAW, NUMBER, -1.0, _site
	)
	assert_eq(digger.get_parent(), _site)
	var id: int = digger.get_target_id()
	digger.set_state(MonsterStateId.Id.DIG, WALL, MonsterStateId.DIG_DIGGING)
	assert_true(await _until(func() -> bool: return _client_sync._held.has(id)), "early")
	var late: Node = await _join("ClientPeer2")
	var late_sync: EnemySync = late.get_node("Combat/Enemies")
	assert_true(await _until(func() -> bool: return late_sync._held.has(id)), "late")
	var held: HeldSpawn = late_sync._held[id]
	assert_eq([held.kind, held.roster_number], [MonsterKinds.FETCHER_BLIND, NUMBER])
	var now: MonsterStateQueue.Entry = held.states.take_due(INF)[0]
	assert_eq([now.state, now.param, now.aux], [
		MonsterStateId.Id.DIG, WALL, MonsterStateId.DIG_DIGGING
	])
	_site.free()
	assert_true(await _until(func() -> bool: return not _client_sync._held.has(id)), "and gone")


func test_a_clients_copy_digs_as_the_host_has_it() -> void:
	var started: float = NetManager.session_time() - 1.0
	var copy: Monster = await _copy_at(MOVER_AT, started, MonsterStateId.Id.DIG)
	assert_eq(copy.get_parent(), _client_packs)
	assert_eq([copy.kind, copy.roster_number], [MonsterKinds.FETCHER_BLIND, NUMBER])
	assert_eq(copy.state, MonsterStateId.Id.DIG)
	assert_eq([copy.state_param, copy.state_aux], [WALL, MonsterStateId.DIG_DIGGING])
	assert_almost_eq(copy.state_started_at, started, EXACT)
	var centres: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	MonsterPose.apply(
		copy.archetype, copy.state, copy.pose_time - copy.state_started_at, copy.state_aux,
		copy.state_param, copy.head_yaw, centres, radii
	)
	var chest: Hitbox = copy.hitboxes.get_hitbox(MonsterPose.CHEST)
	assert_lt(chest.position.distance_to(centres[MonsterPose.CHEST]), 0.01)
	assert_lt(chest.position.y, copy.archetype.pose.chest_centre.y - 0.02, "bent to its work")


func test_a_clients_copy_lies_along_the_hill_as_the_hosts_does() -> void:
	var seed_before: int = GameState.ground_seed
	GameState.ground_seed = SEED
	var land: ChunkManager = ChunkManager.new()
	add_child(land)
	var place: SlopeGround.Place = SlopeGround.find(land.generator, [20.0] as Array[float])[0]
	var copy: Monster = await _copy_at(place.at, NetManager.session_time(), MonsterStateId.Id.ROAM)
	var none: Array[Node3D] = []
	var host_has: Basis = MonsterSlope.new(copy.archetype.pose, none).basis_at(place.at, MOVER_YAW)
	gut.p("On %.1f degrees the copy leans %.1f" % [
		place.slope, rad_to_deg(copy.tilt.y.angle_to(Vector3.UP))
	])
	assert_gt(copy.tilt.y.angle_to(Vector3.UP), deg_to_rad(8.0))
	assert_lt(copy.tilt.y.angle_to(host_has.y), 0.01, "worked out alike from the same ground")
	land.free()
	GameState.ground_seed = seed_before


## A client's copy of a blind fetcher at `at`, drawn from the host's snapshots.
func _copy_at(at: Vector3, started: float, state: int) -> Monster:
	_register_client_packs()
	var is_digging: bool = state == MonsterStateId.Id.DIG
	Combat.enemies._spawn.rpc_id(
		_client_id(), COPY_ID, MonsterKinds.FETCHER_BLIND, -1, at, MOVER_YAW, 60.0,
		state, started, WALL if is_digging else Vector3.ZERO, 1 if is_digging else 0, NUMBER,
	)
	await _until(func() -> bool: return _client_sync.get_monster(COPY_ID) != null)
	var copy: Monster = _client_sync.get_monster(COPY_ID)
	_host_mover(COPY_ID, at)
	_sync_client_clock()
	assert_true(await _until(func() -> bool: return copy.visible, DRAW_TICKS), "drawn")
	await wait_physics_frames(10)
	return copy
