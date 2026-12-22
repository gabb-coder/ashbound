extends FigureCase
## Where a monster's paws are, as it goes, turns, winds up, leaps and lands
## (host, offline): put down where they stay, never left behind, still and
## silent from an attack's commit to its strike.

const LUNGE: int = MonsterFixtures.LUNGE
const RAKE: int = MonsterFixtures.RAKE
## A stalk's speed, m/s, before a windup.
const STALK: Vector3 = Vector3(0.0, 0.0, -2.5)
## No paw is left farther from its place than this, turning on the spot, m.
const LEFT_BEHIND: float = 0.6


func test_a_paw_that_is_down_does_not_slide() -> void:
	var monster: Monster = _still()
	var paws: MonsterPaws = _figure(monster).legs.paws
	await _drive(monster, WALK, 1.0)
	var held: Dictionary[int, Vector3] = {}
	var slid: Array[float] = [0.0]
	var seen: Array[int] = [0]
	var watch: Callable = func() -> void:
		for leg: int in MonsterGait.LEGS:
			if not paws.is_down(leg):
				held.erase(leg)
				continue
			if held.has(leg):
				seen[0] += 1
				slid[0] = maxf(slid[0], held[leg].distance_to(paws.position_of(leg)))
			held[leg] = paws.position_of(leg)
	await _drive(monster, WALK, 1.5, watch)
	await _drive(monster, Vector3.ZERO, 1.0, watch, 1.0)
	assert_gt(seen[0], 100, "paws were down")
	assert_almost_eq(slid[0], 0.0, 0.0001, "and stayed put, going and turning")


func test_paws_land_as_it_goes_and_stop_when_it_does() -> void:
	var monster: Monster = _still()
	await _drive(monster, WALK, 2.0)
	assert_between(_landings.size(), 6, 20, "a walk's worth of paws")
	for landing: Array in _landings:
		assert_eq(landing[1], DIRT, "on the ground it is on")
		assert_almost_eq((landing[0] as Vector3).y, STAND_AT.y, 0.02, "at its height")
	await _drive(monster, Vector3.ZERO, 1.5)
	_landings.clear()
	await _drive(monster, Vector3.ZERO, 1.0)
	assert_eq(_landings.size(), 0, "standing still, nothing steps")
	assert_lt(_worst_paw(monster), _figure(monster).settings.settle_stray, "every paw under it")


func test_turning_on_the_spot_steps_round_and_is_heard() -> void:
	for degrees: float in [30.0, 90.0, 180.0]:
		var monster: Monster = _still()
		await _drive(monster, Vector3.ZERO, 0.3)
		_landings.clear()
		var worst: Array[float] = [0.0]
		var highest: Array[float] = [0.0]
		var watch: Callable = func() -> void:
			worst[0] = maxf(worst[0], _worst_paw(monster))
			for leg: int in MonsterGait.LEGS:
				var up: float = _figure(monster).legs.paws.position_of(leg).y - STAND_AT.y
				highest[0] = maxf(highest[0], up)
		await _drive(monster, Vector3.ZERO, 180.0 / degrees, watch, deg_to_rad(degrees))
		assert_lt(worst[0], LEFT_BEHIND, "at %d degrees a second" % int(degrees))
		assert_gte(_landings.size(), 6, "its paws are heard")
		assert_gt(highest[0], 0.05, "and lifted, not dragged")
		monster.queue_free()


func test_no_paw_moves_or_sounds_from_the_commit_to_the_strike() -> void:
	for index: int in [LUNGE, RAKE]:
		for turn: float in [0.0, 2.0]:
			var monster: Monster = _still()
			await _drive(monster, STALK, 1.0)
			monster.set_state(MonsterStateId.Id.WINDUP, Vector3.FORWARD, index)
			var attack: MonsterAttack = monster.archetype.attacks[index]
			await _drive(monster, Vector3.ZERO, attack.commit_at, Callable(self, "get_name"), turn)
			var commit: float = monster.state_started_at + attack.commit_at
			await _drive(monster, Vector3.ZERO, 0.05)
			var paws: MonsterPaws = _figure(monster).legs.paws
			var stood: Array = range(MonsterGait.LEGS).map(paws.position_of)
			await _drive(monster, Vector3.ZERO, attack.windup_seconds - attack.commit_at - 0.1)
			var late: Array = _landings.filter(
				func(landing: Array) -> bool: return landing[3] > commit + 0.02)
			assert_eq(late.size(), 0, "%s, turning %.0f: silent" % [attack.id, turn])
			for leg: int in MonsterGait.LEGS:
				var moved: float = (stood[leg] as Vector3).distance_to(paws.position_of(leg))
				assert_almost_eq(moved, 0.0, 0.001, "%s: paw %d is still" % [attack.id, leg])
			_landings.clear()
			monster.queue_free()


func test_a_lunge_leaves_the_ground_once_and_skids_as_it_lands() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.3)
	var skids: Array[float] = []
	_figure(monster).skidded.connect(func() -> void: skids.append(monster.pose_time))
	var attack: MonsterAttack = monster.archetype.attacks[LUNGE]
	monster.set_state(MonsterStateId.Id.STRIKE, Vector3.FORWARD, LUNGE)
	var started: float = monster.state_started_at
	for tick: int in ceili(attack.travel_seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var delta: float = get_physics_process_delta_time()
		var speed: float = MonsterMotor.lunge_velocity(attack, tick * delta)
		monster.travel(Vector3.FORWARD * speed, delta)
	await wait_physics_frames(2)
	var lands: float = started + attack.travel_seconds * _figure(monster).settings.leap_share
	assert_eq(_landings.size(), MonsterGait.LEGS, "each paw comes down once")
	for landing: Array in _landings:
		assert_almost_eq(landing[3] as float, lands, 0.05, "as the leap ends")
	assert_eq(skids.size(), 1, "still going, it skids")


func test_a_leap_that_ends_standing_does_not_skid() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.3)
	watch_signals(_figure(monster))
	monster.set_state(MonsterStateId.Id.STRIKE, Vector3.FORWARD, LUNGE)
	await _drive(monster, Vector3.ZERO, monster.archetype.attacks[LUNGE].travel_seconds + 0.1)
	assert_eq(_landings.size(), MonsterGait.LEGS)
	assert_signal_not_emitted(_figure(monster), "skidded")


func test_moving_the_origin_does_not_move_its_paws() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.3)
	var paws: MonsterPaws = _figure(monster).legs.paws
	var before: Vector3 = paws.position_of(MonsterGait.Leg.FORE_LEFT)
	WorldOrigin.update_origin(Vector3(600.0, 0.0, 0.0))
	_world.position -= Vector3(600.0, 0.0, 0.0)
	await wait_physics_frames(3)
	assert_almost_eq(paws.position_of(MonsterGait.Leg.FORE_LEFT), before, Vector3.ONE * 0.05)


func test_a_body_that_is_moved_takes_its_paws_along() -> void:
	var monster: Monster = _still()
	await _drive(monster, Vector3.ZERO, 0.3)
	_landings.clear()
	monster.global_position += Vector3(20.0, 0.0, 0.0)
	await wait_physics_frames(3)
	assert_lt(_worst_paw(monster), 0.05)
	assert_eq(_landings.size(), 0, "without a step")
